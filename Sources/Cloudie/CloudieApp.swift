import SwiftUI
import Combine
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
    private var notifier: QuotaNotifier?
    private var widgetUpdater: WidgetUpdater?
    private var settingsSubscription: AnyCancellable?
    private let loginItem = LoginItem()
    private let preferences = Preferences()
    private let history = HistoryStore()
    private lazy var historyWindow = AppWindow(title: "Usage History") { [history] in
        AnyView(HistoryView(store: history))
    }
    private lazy var settingsWindow = AppWindow(title: "Cloudie Settings") { [loginItem, preferences] in
        AnyView(SettingsView(loginItem: loginItem, preferences: preferences))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let claude = UsageStore(provider: OAuthUsageProvider(), cache: SnapshotCache(provider: .claude))
        // Asks the running Antigravity app's local language server (127.0.0.1 only).
        let antigravity = UsageStore(provider: AntigravityUsageProvider(),
                                     cache: SnapshotCache(provider: .antigravity))
        let codex = UsageStore(provider: CodexUsageProvider(), cache: SnapshotCache(provider: .codex))
        let stores: [(ProviderID, UsageStore)] = [(.claude, claude), (.antigravity, antigravity), (.codex, codex)]
        let notifier = QuotaNotifier()
        let history = history
        for (provider, store) in stores {
            store.onSnapshot = {
                notifier.handle($0, from: provider)
                history.record($0, from: provider)
            }
        }
        self.notifier = notifier
        widgetUpdater = WidgetUpdater(stores: stores, preferences: preferences)
        settingsSubscription = preferences.$refreshMinutes
            .combineLatest(preferences.$enabledProviders)
            .sink { minutes, enabled in
                for (provider, store) in stores {
                    store.configure(interval: TimeInterval(minutes * 60), isActive: enabled.contains(provider))
                }
            }
        statusItem = StatusItemController(claude: claude, antigravity: antigravity, codex: codex,
                                          preferences: preferences, history: history,
                                          openHistory: { [weak self] in self?.historyWindow.show() },
                                          openSettings: { [weak self] in self?.settingsWindow.show() })
    }
}
