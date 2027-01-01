import AppKit
import Combine
import SwiftUI
import CloudieCore
import CloudieUI

private struct IconContent: Equatable {
    let provider: ProviderID
    let headline: Headline?
}

/// Borderless panel that can take keyboard focus (← →, ⌘Q, Esc) without activating the app,
/// like the system's Wi-Fi and Control Center panels.
final class StatusPanel: NSPanel {
    var onCancel: (() -> Void)?
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { onCancel?() }
}

/// Owns the menu bar icon and its panel. Replaces SwiftUI's MenuBarExtra, which gives no
/// control over dismissal: this panel closes, like Wi-Fi's, on a click anywhere outside it,
/// when another app becomes active, when the Space changes, or on Esc.
@MainActor
final class StatusItemController: NSObject {
    private let claude: UsageStore
    private let antigravity: UsageStore
    private let codex: UsageStore
    private let openSettings: () -> Void
    private let openHistory: () -> Void
    private let preferences: Preferences
    private let history: HistoryStore
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private lazy var panel: StatusPanel = makePanel()
    private var outsideClickMonitor: Any?
    private var hotkeyManager: GlobalHotkeyManager?
    private var cancellables = Set<AnyCancellable>()
    /// A click on the icon while open first makes the panel resign key (closing it), then
    /// reaches the icon's action; without this the panel would reopen at once.
    private var lastClosed = Date.distantPast

    init(claude: UsageStore, antigravity: UsageStore, codex: UsageStore, preferences: Preferences, history: HistoryStore,
         openHistory: @escaping () -> Void, openSettings: @escaping () -> Void) {
        self.openHistory = openHistory
        self.openSettings = openSettings
        self.preferences = preferences
        self.history = history
        self.claude = claude
        self.antigravity = antigravity
        self.codex = codex
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(toggle)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        // The menu bar follows the first provider that is switched on (Claude by default).
        let settings = preferences.$menuBarMetric
            .combineLatest(preferences.$thresholds, preferences.$enabledProviders)
        claude.$state
            .combineLatest(antigravity.$state, codex.$state, settings)
            .map { claudeState, antigravityState, codexState, settings -> IconContent in
                let (metric, thresholds, enabled) = settings
                let provider = enabled.first ?? .claude
                let states = [ProviderID.claude: claudeState, .antigravity: antigravityState, .codex: codexState]
                let state = states[provider] ?? claudeState
                return IconContent(provider: provider,
                                   headline: state.snapshot?.headline(for: metric, thresholds: thresholds))
            }
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] content in self?.updateIcon(content) }
            .store(in: &cancellables)

        let workspace = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification] {
            workspace.publisher(for: name)
                .sink { [weak self] _ in Task { @MainActor in self?.close() } }
                .store(in: &cancellables)
        }

        hotkeyManager = GlobalHotkeyManager { [weak self] in self?.toggle() }
        preferences.$hotkey
            .sink { [weak self] choice in
                guard let self, let status = self.hotkeyManager?.register(choice.config) else { return }
                self.preferences.hotkeyStatus = status
            }
            .store(in: &cancellables)
    }

    /// The window chosen in Settings; by default the fullest, so a full weekly quota never
    /// shows as a low number.
    private func updateIcon(_ content: IconContent) {
        let headline = content.headline
        guard let button = statusItem.button else { return }
        button.image = MenuBarIcon.image(percent: headline?.percent, level: headline?.level ?? .normal)
        button.setAccessibilityLabel(headline.map { "Cloudie, \(content.provider.displayName) \($0.window) \($0.percent) percent used" }
                                     ?? "Cloudie")
    }

    @objc private func toggle() {
        if panel.isVisible {
            close()
        } else if Date().timeIntervalSince(lastClosed) > 0.3 {
            open()
        }
    }

    private func open() {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }
        let size = panel.contentView?.fittingSize ?? .zero
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero
        // Centred under the icon, kept on screen, a few points below the menu bar.
        let x = min(max(anchor.midX - size.width / 2, screen.minX + 8), screen.maxX - size.width - 8)
        panel.setFrame(NSRect(x: x, y: anchor.minY - size.height - 6, width: size.width, height: size.height),
                       display: true)
        panel.invalidateShadow()
        panel.makeKeyAndOrderFront(nil)
        button.highlight(true)

        // Clicks in other apps (and on the desktop) never reach our windows: watch them globally.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
                Task { @MainActor in self?.close() }
            }
    }

    func close() {
        if let outsideClickMonitor { NSEvent.removeMonitor(outsideClickMonitor) }
        outsideClickMonitor = nil
        guard panel.isVisible else { return }
        panel.orderOut(nil)
        statusItem.button?.highlight(false)
        lastClosed = Date()
    }

    private func makePanel() -> StatusPanel {
        let panel = StatusPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.onCancel = { [weak self] in self?.close() }

        // Frosted, rounded background like the system menu bar panels.
        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 14
        background.layer?.cornerCurve = .continuous
        background.layer?.masksToBounds = true

        let hosting = NSHostingView(rootView: UsagePopoverView(
            claude: claude, antigravity: antigravity, codex: codex, preferences: preferences, history: history,
            onHistory: { [weak self] in
                self?.close()
                self?.openHistory()
            },
            onSettings: { [weak self] in
                self?.close()
                self?.openSettings()
            }))
        hosting.translatesAutoresizingMaskIntoConstraints = false
        background.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: background.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])
        panel.contentView = background

        // Clicking another window of any app, or Cmd-Tab, takes key focus away.
        NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification, object: panel)
            .sink { [weak self] _ in Task { @MainActor in self?.close() } }
            .store(in: &cancellables)
        return panel
    }
}
