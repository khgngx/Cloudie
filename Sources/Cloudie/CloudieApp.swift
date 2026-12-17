import SwiftUI
import CloudieCore
import CloudieUI

@main
struct CloudieApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    // The menu bar item and its panel live in StatusItemController (AppKit), which can close
    // the panel on outside clicks like the system's Wi-Fi menu. A Scene is still required.
    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = StatusItemController(
            claude: UsageStore(provider: OAuthUsageProvider()),
            // Asks the running Antigravity app's local language server (127.0.0.1 only).
            antigravity: UsageStore(provider: AntigravityUsageProvider()))
    }
}
