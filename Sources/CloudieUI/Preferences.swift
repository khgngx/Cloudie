import Foundation
import CloudieCore

/// The user's choices, saved as they change. Invalid values are never stored.
@MainActor
public final class Preferences: ObservableObject {
    public static let refreshChoices = [1, 5, 15, 30]

    private let defaults: UserDefaults

    @Published public var menuBarMetric: MenuBarMetric {
        didSet { defaults.set(menuBarMetric.rawValue, forKey: "menuBarMetric") }
    }
    @Published public var thresholds: LevelThresholds {
        didSet {
            defaults.set(thresholds.warning, forKey: "warningThreshold")
            defaults.set(thresholds.critical, forKey: "criticalThreshold")
        }
    }
    @Published public var refreshMinutes: Int {
        didSet {
            guard Self.refreshChoices.contains(refreshMinutes) else {
                refreshMinutes = oldValue
                return
            }
            defaults.set(refreshMinutes, forKey: "refreshMinutes")
        }
    }
    @Published public var hotkey: HotkeyChoice {
        didSet { defaults.set(hotkey.rawValue, forKey: "hotkey") }
    }
    /// What happened when the shortcut was registered; reported by the app, not saved.
    @Published public var hotkeyStatus = GlobalHotkeyStatus.disabled
    /// Never empty, in tab order.
    @Published public private(set) var enabledProviders: [ProviderID] {
        didSet { defaults.set(enabledProviders.map(\.rawValue), forKey: "enabledProviders") }
    }

    public init(defaults: UserDefaults = .standard, isCodexInstalled: Bool = CodexAppServer.find() != nil) {
        self.defaults = defaults
        menuBarMetric = defaults.string(forKey: "menuBarMetric").flatMap(MenuBarMetric.init) ?? .highest
        thresholds = LevelThresholds(warning: defaults.integer(forKey: "warningThreshold"),
                                     critical: defaults.integer(forKey: "criticalThreshold")) ?? .standard
        hotkey = defaults.string(forKey: "hotkey").flatMap(HotkeyChoice.init) ?? .controlOptionC
        let minutes = defaults.integer(forKey: "refreshMinutes")
        refreshMinutes = Self.refreshChoices.contains(minutes) ? minutes : 5
        let saved = defaults.stringArray(forKey: "enabledProviders") ?? []
        let enabled = ProviderID.allCases.filter { saved.contains($0.rawValue) }
        // Codex is on by default only where its CLI is installed.
        enabledProviders = enabled.isEmpty ? ProviderID.allCases.filter { $0 != .codex || isCodexInstalled } : enabled
    }

    public func setEnabled(_ on: Bool, _ provider: ProviderID) {
        let next = ProviderID.allCases.filter { $0 == provider ? on : enabledProviders.contains($0) }
        if !next.isEmpty, next != enabledProviders { enabledProviders = next }
    }
}
