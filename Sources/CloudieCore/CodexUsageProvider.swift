import Foundation

/// Codex quota from `codex app-server`, the local JSON-RPC interface the Codex CLI ships for
/// other apps. Codex uses its own sign-in, so Cloudie never sees a token, and the request
/// (`account/rateLimits/read`) only reads: it calls no model.
public struct CodexUsageProvider: UsageProvider {
    /// Sends the request lines and returns the line that answers `responseID`.
    public typealias Exchange = @Sendable (_ lines: [String], _ responseID: Int) async throws -> Data

    static let responseID = 2
    static let request = [
        #"{"id":1,"method":"initialize","params":{"clientInfo":{"name":"cloudie","title":"Cloudie","version":"1"}}}"#,
        #"{"method":"initialized"}"#,
        #"{"id":2,"method":"account/rateLimits/read"}"#,
    ]

    private let exchange: Exchange

    public init(exchange: @escaping Exchange = { try await CodexAppServer.exchange(lines: $0, responseID: $1) }) {
        self.exchange = exchange
    }

    public func fetch() async throws -> UsageSnapshot {
        try CodexRateLimitParser.parse(await exchange(Self.request, Self.responseID))
    }
}

public enum CodexRateLimitParser {
    private struct Reply: Decodable {
        struct Failure: Decodable { let message: String }
        struct Result: Decodable {
            let rateLimits: Limits
            let rateLimitsByLimitId: [String: Limits]?
        }
        struct Limits: Decodable {
            let limitId: String?
            let limitName: String?
            let primary: Window?
            let secondary: Window?
        }
        struct Window: Decodable {
            let usedPercent: Double
            let windowDurationMins: Int?
            let resetsAt: Double?
        }
        let result: Result?
        let error: Failure?
    }

    public static func parse(_ data: Data) throws -> UsageSnapshot {
        let reply: Reply
        do {
            reply = try JSONDecoder().decode(Reply.self, from: data)
        } catch {
            throw UsageError.unexpectedResponse("Codex rate limits could not be read")
        }
        if let error = reply.error { throw UsageError.codex(error.message) }
        guard let result = reply.result else { throw UsageError.unexpectedResponse("no Codex result") }

        // The main limit first, then any extra per-model limits in a stable order.
        let extras = (result.rateLimitsByLimitId ?? [:])
            .filter { $0.key != result.rateLimits.limitId }
            .sorted { $0.key < $1.key }
        let groups = [group(result.rateLimits, fallback: "Codex")] + extras.map { group($0.value, fallback: $0.key) }
        let filled = groups.filter { !$0.windows.isEmpty }
        guard !filled.isEmpty else { throw UsageError.codex("This account reports no usage limits.") }
        return UsageSnapshot(groups: filled)
    }

    private static func group(_ limits: Reply.Limits, fallback: String) -> UsageGroup {
        UsageGroup(name: limits.limitName ?? fallback, windows: [limits.primary, limits.secondary].compactMap { window in
            guard let window else { return nil }
            let meter = UsageMeter(percent: window.usedPercent,
                                   resetsAt: window.resetsAt.map { Date(timeIntervalSince1970: $0) })
            switch window.windowDurationMins {
            case 300: return UsageWindow(.session, meter: meter)
            case 10_080: return UsageWindow(.weekly, meter: meter)
            default: return UsageWindow(title: title(minutes: window.windowDurationMins), meter: meter)
            }
        })
    }

    /// The window lengths depend on the plan (the free plan has a single 30-day one).
    static func title(minutes: Int?) -> String {
        guard let minutes, minutes > 0 else { return "Usage" }
        if (40_320...44_640).contains(minutes) { return "Monthly" }
        return minutes % 1_440 == 0 ? "\(minutes / 1_440)-day" : "\(max(1, minutes / 60))-hour"
    }
}

/// Runs `codex app-server` for one request.
public enum CodexAppServer {
    /// Menu bar apps don't get the shell's PATH, so look where the installers put the CLI.
    public static func find(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> URL? {
        ["/opt/homebrew/bin/codex", "/usr/local/bin/codex", home.path + "/.local/bin/codex"]
            .first(where: isExecutable)
            .map { URL(fileURLWithPath: $0) }
    }

    public static func exchange(lines: [String], responseID: Int) async throws -> Data {
        guard let codex = find() else { throw UsageError.codex("Codex CLI is not installed.") }
        return try await exchange(executable: codex, arguments: ["app-server"], lines: lines,
                                  responseID: responseID, timeout: 20)
    }

    static func exchange(executable: URL, arguments: [String], lines: [String],
                         responseID: Int, timeout: TimeInterval) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            // Reading blocks its thread, so keep it off Swift's cooperative pool.
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(with: Result {
                    try run(executable, arguments, lines, responseID, timeout)
                })
            }
        }
    }

    private static func run(_ executable: URL, _ arguments: [String], _ lines: [String],
                            _ responseID: Int, _ timeout: TimeInterval) throws -> Data {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        let stdin = Pipe(), stdout = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        // Writing to a process that already quit must fail with an error, not kill Cloudie.
        _ = fcntl(stdin.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        do {
            try process.run()
            try stdin.fileHandleForWriting.write(contentsOf: Data((lines.joined(separator: "\n") + "\n").utf8))
        } catch {
            if process.isRunning { process.terminate() }
            throw UsageError.codex("Could not talk to Codex: \(error.localizedDescription)")
        }
        // Ending the process ends the read loop below, so a silent server cannot hang it.
        let watchdog = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: watchdog)
        defer {
            watchdog.cancel()
            try? stdin.fileHandleForWriting.close()
            if process.isRunning { process.terminate() }
        }

        struct Envelope: Decodable { let id: Int?; let method: String? }
        var buffer = Data()
        while true {
            let chunk = stdout.fileHandleForReading.availableData
            guard !chunk.isEmpty else { throw UsageError.codex("Codex did not answer.") }
            buffer.append(chunk)
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = Data(buffer[buffer.startIndex..<newline])
                buffer.removeSubrange(buffer.startIndex...newline)
                // Notifications and the server's own requests carry a method; answers don't.
                if let envelope = try? JSONDecoder().decode(Envelope.self, from: line),
                   envelope.id == responseID, envelope.method == nil { return line }
            }
        }
    }
}
