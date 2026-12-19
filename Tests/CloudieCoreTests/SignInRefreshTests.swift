import XCTest
@testable import CloudieCore

/// A credential store whose token a refresh can replace.
private final class FakeStore: CredentialStore, @unchecked Sendable {
    var current: ClaudeCredentials
    private(set) var refreshes = 0
    private let renewed: ClaudeCredentials?

    init(_ current: ClaudeCredentials, renewed: ClaudeCredentials? = nil) {
        self.current = current
        self.renewed = renewed
    }
    func load() throws -> ClaudeCredentials { current }
    func refresh() {
        refreshes += 1
        if let renewed { current = renewed }
    }
}

final class SignInRefreshTests: XCTestCase {
    private let expired = ClaudeCredentials(accessToken: "old", expiresAt: .distantPast)
    private let valid = ClaudeCredentials(accessToken: "new", expiresAt: .distantFuture)

    private func provider(_ store: FakeStore) -> OAuthUsageProvider {
        OAuthUsageProvider(credentials: store, refreshSignIn: { store.refresh() })
    }

    func testValidTokenIsUsedWithoutRefreshing() async throws {
        let store = FakeStore(valid)
        let creds = try await provider(store).validCredentials()
        XCTAssertEqual(creds, valid)
        XCTAssertEqual(store.refreshes, 0)
    }

    func testExpiredTokenIsRenewedOnce() async throws {
        let store = FakeStore(expired, renewed: valid)
        let creds = try await provider(store).validCredentials()
        XCTAssertEqual(creds, valid)
        XCTAssertEqual(store.refreshes, 1)
    }

    func testStillExpiredAfterRefreshReportsExpiry() async {
        let store = FakeStore(expired)
        do {
            _ = try await provider(store).validCredentials()
            XCTFail("expected tokenExpired")
        } catch {
            XCTAssertEqual(error as? UsageError, .tokenExpired)
        }
        XCTAssertEqual(store.refreshes, 1)
    }

    func testFindsFirstInstalledClaude() {
        let home = URL(fileURLWithPath: "/Users/me")
        XCTAssertEqual(ClaudeSignInRefresher.findClaude(home: home) { $0 == "/opt/homebrew/bin/claude" }?.path,
                       "/opt/homebrew/bin/claude")
        XCTAssertNil(ClaudeSignInRefresher.findClaude(home: home) { _ in false })
    }

    func testEnvironmentDropsClaudeVariablesAndKeepsOthers() {
        let env = ClaudeSignInRefresher.environment(
            from: ["HOME": "/Users/me", "PATH": "/usr/bin", "CLAUDECODE": "1", "ANTHROPIC_BASE_URL": "x"],
            claude: URL(fileURLWithPath: "/Users/me/.local/bin/claude"))
        XCTAssertEqual(env, ["HOME": "/Users/me", "PATH": "/Users/me/.local/bin:/usr/bin"])
    }
}
