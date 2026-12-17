import SwiftUI
import CloudieCore
import CloudieUI

@main
struct CloudieApp: App {
    @StateObject private var claude = UsageStore(provider: OAuthUsageProvider())
    // Asks the running Antigravity app's local language server (127.0.0.1 only).
    @StateObject private var antigravity = UsageStore(provider: AntigravityUsageProvider())

    var body: some Scene {
        // .window style gives a custom SwiftUI popover instead of a plain menu.
        MenuBarExtra {
            UsagePopoverView(claude: claude, antigravity: antigravity)
        } label: {
            // The most constraining Claude window (session or weekly), so a full weekly quota
            // never shows as a low number.
            let headline = claude.headline
            Image(nsImage: MenuBarIcon.image(percent: headline?.percent, level: headline?.level ?? .normal))
        }
        .menuBarExtraStyle(.window)
    }
}
