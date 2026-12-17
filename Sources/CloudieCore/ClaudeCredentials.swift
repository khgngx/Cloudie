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

/// Reads Claude Code's own Keychain item. macOS shows an access prompt the first time;
/// we only ever READ. We never refresh the token: refreshing here could rotate the refresh
/// token and sign Claude Code out. Claude Code itself keeps the access token fresh.
public struct KeychainCredentialStore: CredentialStore {
    public init() {}

    public func load() throws -> ClaudeCredentials {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Claude Code-credentials",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw UsageError.noCredentials
        }
        return try ClaudeCredentials.parse(data)
    }
}
