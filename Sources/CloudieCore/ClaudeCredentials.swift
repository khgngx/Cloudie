import Foundation
import Security

/// The OAuth access token Claude Code keeps in the macOS Keychain.
public struct ClaudeCredentials: Equatable, Sendable {
    public let accessToken: String
    public let expiresAt: Date?

    public func isExpired(now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now
    }

    /// Parses the Keychain item's JSON: {"claudeAiOauth": {"accessToken": ..., "expiresAt": <ms>}}.
    public static func parse(_ data: Data) throws -> ClaudeCredentials {
        struct Item: Decodable {
            struct OAuth: Decodable { let accessToken: String; let expiresAt: Double? }
            let claudeAiOauth: OAuth?
        }
        guard let oauth = (try? JSONDecoder().decode(Item.self, from: data))?.claudeAiOauth,
              !oauth.accessToken.isEmpty else {
            throw UsageError.noCredentials
        }
        return ClaudeCredentials(
            accessToken: oauth.accessToken,
            expiresAt: oauth.expiresAt.map { Date(timeIntervalSince1970: $0 / 1000) }
        )
    }
}

public protocol CredentialStore: Sendable {
    func load() throws -> ClaudeCredentials
}

/// Runs a command and returns its exit status and standard output.
public typealias CommandRunner = @Sendable (_ executable: URL, _ arguments: [String]) throws -> (status: Int32, output: Data)

/// Reads Claude Code's own Keychain item through `/usr/bin/security`, the same tool Claude Code
/// uses to write it.
///
/// Why not `SecItemCopyMatching`: Claude Code rewrites the item with `security
/// add-generic-password` whenever it refreshes its token, and that drops any "Always Allow"
/// granted to Cloudie, so macOS asked for the password again every few hours. The item always
/// trusts `security` (it is the tool that created it), so reading through it never prompts.
///
/// We only ever READ. We never refresh the token: refreshing here could rotate the refresh
/// token and sign Claude Code out. Claude Code itself keeps the access token fresh.
public struct SecurityToolCredentialStore: CredentialStore {
    static let tool = URL(fileURLWithPath: "/usr/bin/security")
    static let arguments = ["find-generic-password", "-s", "Claude Code-credentials", "-w"]
    /// `security` exits with this when no item matches.
    static let itemNotFound: Int32 = 44

    private let run: CommandRunner

    public init(run: @escaping CommandRunner = { try SecurityToolCredentialStore.runProcess($0, $1) }) {
        self.run = run
    }

    public func load() throws -> ClaudeCredentials {
        let (status, output) = try run(Self.tool, Self.arguments)
        switch status {
        case 0: return try ClaudeCredentials.parse(output)
        case Self.itemNotFound: throw UsageError.noCredentials
        default: throw UsageError.keychain("security exited with status \(status)")
        }
    }

    /// Runs the tool with a fixed argument list (no shell), and gives up after `timeout` so a
    /// stuck Keychain never blocks a refresh for good.
    public static func runProcess(_ executable: URL, _ arguments: [String]) throws -> (status: Int32, output: Data) {
        try runProcess(executable, arguments, timeout: 15)
    }

    static func runProcess(_ executable: URL, _ arguments: [String],
                           timeout: TimeInterval, environment: [String: String]? = nil,
                           directory: URL? = nil) throws -> (status: Int32, output: Data) {
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        if let environment { process.environment = environment }
        if let directory { process.currentDirectoryURL = directory }
        process.standardInput = FileHandle.nullDevice
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        do {
            try process.run()
        } catch {
            throw UsageError.keychain("could not run \(executable.path): \(error.localizedDescription)")
        }
        // Both tools print a few KB, well under the pipe buffer, so waiting before reading is safe.
        guard finished.wait(timeout: .now() + timeout) == .success else {
            process.terminate()
            throw UsageError.keychain("timed out reading the Keychain")
        }
        return (process.terminationStatus, stdout.fileHandleForReading.readDataToEndOfFile())
    }
}
