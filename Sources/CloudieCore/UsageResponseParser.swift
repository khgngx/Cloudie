import Foundation

/// Parses the response of GET https://api.anthropic.com/api/oauth/usage.
///
/// UNDOCUMENTED endpoint (reverse-engineered by the community, confirmed by a live call on
/// 2026-12-17). Field names may change without notice, so parsing is strict about the fields
/// we need and ignores everything else.
public enum UsageResponseParser {
    private struct Window: Decodable {
        let utilization: Double?
        let utilization_precise: Double?
        let resets_at: String?
    }

    private struct Response: Decodable {
        let five_hour: Window?
        let seven_day: Window?
    }

    public static func parse(_ data: Data) throws -> UsageSnapshot {
        let response: Response
        do {
            response = try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw UsageError.unexpectedResponse("not the expected JSON shape")
        }
        guard response.five_hour != nil || response.seven_day != nil else {
            throw UsageError.unexpectedResponse("no five_hour or seven_day window")
        }
        return UsageSnapshot(groups: [
            UsageGroup(
                name: "Claude",
                session: UsageMeter(percent: percent(response.five_hour),
                                    resetsAt: ISODate.parse(response.five_hour?.resets_at)),
                weekly: UsageMeter(percent: percent(response.seven_day),
                                   resetsAt: ISODate.parse(response.seven_day?.resets_at))
            ),
        ])
    }

    private static func percent(_ window: Window?) -> Double {
        let value = window?.utilization_precise ?? window?.utilization ?? 0
        return min(max(value, 0), 100)
    }

}

/// ISO 8601 timestamps as both services send them, with or without fractional seconds.
enum ISODate {
    static func parse(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        let plain = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return plain.date(from: string) ?? fractional.date(from: string)
    }
}

public enum UsageError: LocalizedError, Equatable {
    case noCredentials
    /// Reading Claude Code's Keychain item failed for a reason other than it being missing.
    case keychain(String)
    case tokenExpired
    case unauthorized
    case http(Int)
    case unexpectedResponse(String)
    case network(String)
    /// Codex is missing, signed out or did not answer.
    case codex(String)
    /// Antigravity is closed (no running language server to ask).
    case appNotRunning(String)

    public var errorDescription: String? {
        switch self {
        case .codex(let detail):
            return "Codex: \(detail)"
        case .appNotRunning(let app):
            return "\(app) is not running. Open it to see its quota."
        case .keychain(let detail):
            return "Couldn't read Claude Code's sign-in from the Keychain (\(detail))."
        case .noCredentials:
            return "No Claude Code sign-in found. Sign in to Claude Code first."
        case .tokenExpired:
            return "Claude Code sign-in expired and couldn't be renewed. Run \"claude\" in Terminal, type /login, then press Refresh."
        case .unauthorized:
            return "Usage request was rejected (401). Open Claude Code to refresh sign-in."
        case .http(let code):
            return "Usage request failed (HTTP \(code))."
        case .unexpectedResponse(let detail):
            return "Unexpected usage response: \(detail)."
        case .network(let detail):
            return "Network error: \(detail)"
        }
    }
}
