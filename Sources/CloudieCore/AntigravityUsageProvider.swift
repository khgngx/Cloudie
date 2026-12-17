import Foundation

/// Where the running Antigravity language server listens, read from the discovery file it
/// writes for its own CLI: ~/.gemini/antigravity/daemon/hub_<port>.json
/// ({"pid", "httpPort", "httpsPort", "csrfToken", "lsVersion"}).
///
/// UNDOCUMENTED (found by inspecting a live install on 2026-12-17). The CSRF token only
/// authorises calls to that local server; it is never logged or sent anywhere else.
public struct AntigravityEndpoint: Equatable, Sendable {
    public let pid: Int32
    public let httpPort: Int
    let csrfToken: String

    public init(pid: Int32, httpPort: Int, csrfToken: String) {
        self.pid = pid
        self.httpPort = httpPort
        self.csrfToken = csrfToken
    }

    private struct DaemonFile: Decodable {
        let pid: Int32
        let httpPort: Int
        let csrfToken: String
    }

    /// nil when the file is not a usable discovery file.
    public static func parse(_ data: Data) -> AntigravityEndpoint? {
        guard let file = try? JSONDecoder().decode(DaemonFile.self, from: data),
              file.pid > 0, (1...65535).contains(file.httpPort), !file.csrfToken.isEmpty
        else { return nil }
        return AntigravityEndpoint(pid: file.pid, httpPort: file.httpPort, csrfToken: file.csrfToken)
    }
}

public protocol AntigravityLocator: Sendable {
    func locate() throws -> AntigravityEndpoint
}

/// Picks the newest discovery file whose server process is still alive. Files of servers that
/// crashed are left behind, so the pid check is what tells "closed" from "running".
public struct DaemonFileLocator: AntigravityLocator {
    public let directory: URL
    private let isAlive: @Sendable (Int32) -> Bool

    public init(directory: URL = FileManager.default.homeDirectoryForCurrentUser
                    .appendingPathComponent(".gemini/antigravity/daemon", isDirectory: true),
                isAlive: @escaping @Sendable (Int32) -> Bool = { DaemonFileLocator.processIsAlive($0) }) {
        self.directory = directory
        self.isAlive = isAlive
    }

    public func locate() throws -> AntigravityEndpoint {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        let candidates = files
            .filter { $0.lastPathComponent.hasPrefix("hub_") && $0.pathExtension == "json" }
            .compactMap { url -> (endpoint: AntigravityEndpoint, modified: Date)? in
                guard let data = try? Data(contentsOf: url),
                      let endpoint = AntigravityEndpoint.parse(data),
                      isAlive(endpoint.pid) else { return nil }
                let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? .distantPast
                return (endpoint, modified)
            }
        guard let newest = candidates.max(by: { $0.modified < $1.modified }) else {
            throw UsageError.appNotRunning("Antigravity")
        }
        return newest.endpoint
    }

    /// Signal 0 checks for existence without touching the process. EPERM still means "exists".
    public static func processIsAlive(_ pid: Int32) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }
}

/// Parses `RetrieveUserQuotaSummary` from the Antigravity language server.
///
/// Shape (confirmed live on 2026-12-17): `response.groups[]` = one per model family
/// ("Gemini Models", "Claude and GPT models"), each with `buckets[]` whose `window` is "5h" or
/// "weekly" and which carry `remainingFraction` and `resetTime`. Within a group all models share
/// both limits, so each group maps to one page with a Session and a Weekly tile, like Claude.
/// Protobuf JSON omits zero values: a missing `remainingFraction` means nothing is left.
public enum AntigravityQuotaParser {
    private struct Bucket: Decodable {
        let window: String?
        let displayName: String?
        let remainingFraction: Double?
        let resetTime: String?
    }
    private struct Group: Decodable {
        let displayName: String?
        let buckets: [Bucket]?
    }
    private struct Summary: Decodable { let groups: [Group]? }
    private struct Response: Decodable { let response: Summary? }

    public static func parse(_ data: Data) throws -> UsageSnapshot {
        let decoded: Response
        do {
            decoded = try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw UsageError.unexpectedResponse("not the expected quota summary JSON")
        }
        let groups = (decoded.response?.groups ?? []).compactMap { group -> UsageGroup? in
            let windows = (group.buckets ?? []).map(window(for:))
                .sorted { order($0.title) < order($1.title) }
            guard !windows.isEmpty else { return nil }
            return UsageGroup(name: shortName(group.displayName ?? "Models"), windows: windows)
        }
        guard !groups.isEmpty else {
            throw UsageError.unexpectedResponse("no quota groups in the summary")
        }
        return UsageSnapshot(groups: groups)
    }

    private static func window(for bucket: Bucket) -> UsageWindow {
        let remaining = min(max(bucket.remainingFraction ?? 0, 0), 1)
        let meter = UsageMeter(percent: (1 - remaining) * 100, resetsAt: ISODate.parse(bucket.resetTime))
        switch bucket.window?.lowercased() {
        case "5h": return UsageWindow(.session, meter: meter)
        case "weekly": return UsageWindow(.weekly, meter: meter)
        default: return UsageWindow(title: bucket.displayName ?? bucket.window ?? "Limit", meter: meter)
        }
    }

    /// Session first, then Weekly, then anything new the server adds.
    private static func order(_ title: String) -> Int {
        switch title {
        case UsageWindowKind.session.title: return 0
        case UsageWindowKind.weekly.title: return 1
        default: return 2
        }
    }

    /// "Gemini Models" -> "Gemini", "Claude and GPT models" -> "Claude / GPT".
    static func shortName(_ displayName: String) -> String {
        var name = displayName.trimmingCharacters(in: .whitespaces)
        if name.lowercased().hasSuffix(" models") { name = String(name.dropLast(" models".count)) }
        return name.replacingOccurrences(of: " and ", with: " / ")
    }
}

/// Real Antigravity quotas from its local language server (127.0.0.1 only).
public struct AntigravityUsageProvider: UsageProvider {
    private let locator: AntigravityLocator
    private let session: URLSession

    public init(locator: AntigravityLocator = DaemonFileLocator(), session: URLSession = .shared) {
        self.locator = locator
        self.session = session
    }

    public func fetch() async throws -> UsageSnapshot {
        let endpoint = try locator.locate()
        let url = URL(string: "http://127.0.0.1:\(endpoint.httpPort)/exa.language_server_pb.LanguageServerService/RetrieveUserQuotaSummary")!
        // The server may refresh the summary from Google, so allow longer than a pure local call.
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.httpBody = Data("{}".utf8)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("1", forHTTPHeaderField: "Connect-Protocol-Version")
        request.setValue(endpoint.csrfToken, forHTTPHeaderField: "X-Codeium-Csrf-Token")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cannotConnectToHost {
            // Discovery file outlived its server (e.g. Antigravity quit between checks).
            throw UsageError.appNotRunning("Antigravity")
        } catch {
            throw UsageError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw UsageError.unexpectedResponse("not an HTTP response")
        }
        guard http.statusCode == 200 else { throw UsageError.http(http.statusCode) }
        return try AntigravityQuotaParser.parse(data)
    }
}
