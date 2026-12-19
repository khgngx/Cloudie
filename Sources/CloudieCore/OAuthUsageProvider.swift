import Foundation

/// Real usage numbers from the (undocumented) Claude OAuth usage endpoint.
public struct OAuthUsageProvider: UsageProvider {
    private let credentials: CredentialStore
    private let refreshSignIn: @Sendable () async -> Void
    private let session: URLSession
    private let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!

    public init(credentials: CredentialStore = SecurityToolCredentialStore(),
                refreshSignIn: @escaping @Sendable () async -> Void = { await ClaudeSignInRefresher().refresh() },
                session: URLSession = .shared) {
        self.credentials = credentials
        self.refreshSignIn = refreshSignIn
        self.session = session
    }

    /// The stored token, after giving Claude Code one chance to renew an expired one.
    func validCredentials() async throws -> ClaudeCredentials {
        let stored = try credentials.load()
        guard stored.isExpired() else { return stored }
        await refreshSignIn()
        let renewed = try credentials.load()
        if renewed.isExpired() { throw UsageError.tokenExpired }
        return renewed
    }

    public func fetch() async throws -> UsageSnapshot {
        let creds = try await validCredentials()

        var request = URLRequest(url: endpoint, timeoutInterval: 15)
        request.setValue("Bearer \(creds.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw UsageError.network(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else {
            throw UsageError.unexpectedResponse("not an HTTP response")
        }
        switch http.statusCode {
        case 200: return try UsageResponseParser.parse(data)
        case 401: throw UsageError.unauthorized
        default: throw UsageError.http(http.statusCode)
        }
    }
}
