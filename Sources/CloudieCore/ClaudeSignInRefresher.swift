import Foundation

/// Asks Claude Code to renew its own sign-in when the access token has expired.
///
/// The access token lives about 8 hours and only the Claude Code CLI renews the Keychain item
/// (the Claude desktop app does not), so without this Cloudie goes blind for anyone who rarely
/// opens the CLI. Cloudie never uses the refresh token itself: rotating it behind Claude Code's
/// back could sign the user out.
///
/// `claude -p "/usage"` is a local command: it renews the token without calling a model, so it
/// spends no quota. There is no documented "refresh" command (`claude auth status` does not).
public struct ClaudeSignInRefresher: Sendable {
    /// No settings, MCP servers or tools: skips the user's hooks and plugins, and saves no session.
    static let arguments = ["-p", "/usage", "--output-format", "json", "--no-session-persistence",
                            "--strict-mcp-config", "--setting-sources", "", "--tools", ""]

    public init() {}

    /// Best effort: the caller re-reads the token to learn whether it worked.
    public func refresh() async {
        guard let claude = Self.findClaude() else { return }
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            // Waiting on a process blocks its thread, so keep it off Swift's cooperative pool.
            DispatchQueue.global(qos: .utility).async {
                _ = try? SecurityToolCredentialStore.runProcess(
                    claude, Self.arguments, timeout: 45,
                    environment: Self.environment(from: ProcessInfo.processInfo.environment, claude: claude),
                    directory: FileManager.default.temporaryDirectory)
                done.resume()
            }
        }
    }

    /// Menu bar apps don't get the shell's PATH, so look where the installers put the CLI.
    static func findClaude(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> URL? {
        [home.path + "/.local/bin/claude", home.path + "/.claude/local/claude",
         "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
            .first(where: isExecutable)
            .map { URL(fileURLWithPath: $0) }
    }

    /// Drops CLAUDE*/ANTHROPIC* variables, which could point the CLI at another account or a
    /// parent session, and adds the CLI's folder to PATH (npm installs need `node` beside it).
    static func environment(from base: [String: String], claude: URL) -> [String: String] {
        var env = base.filter { !$0.key.hasPrefix("CLAUDE") && !$0.key.hasPrefix("ANTHROPIC") }
        env["PATH"] = claude.deletingLastPathComponent().path + ":" + (base["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
        return env
    }
}
