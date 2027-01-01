import Foundation

/// Configuration for the system-wide panel toggle shortcut (default: ⌃⌥C).
public struct GlobalHotkeyConfig: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var modifiers: UInt32
    public var isEnabled: Bool

    /// Default virtual key code for 'C' (kVK_ANSI_C = 8).
    public static let defaultKeyCode: UInt32 = 8
    /// Default modifiers: Control + Option (controlKey = 4096, optionKey = 2048).
    public static let defaultModifiers: UInt32 = 4096 | 2048

    public static let `default` = GlobalHotkeyConfig(
        keyCode: defaultKeyCode,
        modifiers: defaultModifiers,
        isEnabled: true
    )

    public init(keyCode: UInt32, modifiers: UInt32, isEnabled: Bool = true) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.isEnabled = isEnabled
    }
}

/// The shortcuts offered in Settings. More than one, so a conflict can be solved by switching.
public enum HotkeyChoice: String, CaseIterable, Sendable {
    case off, controlOptionC, controlOptionU, controlOptionCommandC

    public var title: String {
        switch self {
        case .off: return "Off"
        case .controlOptionC: return "⌃⌥C"
        case .controlOptionU: return "⌃⌥U"
        case .controlOptionCommandC: return "⌃⌥⌘C"
        }
    }

    public var config: GlobalHotkeyConfig {
        let base = GlobalHotkeyConfig.default
        switch self {
        case .off:
            return GlobalHotkeyConfig(keyCode: base.keyCode, modifiers: base.modifiers, isEnabled: false)
        case .controlOptionC:
            return base
        case .controlOptionU:
            return GlobalHotkeyConfig(keyCode: 32, modifiers: base.modifiers)          // kVK_ANSI_U
        case .controlOptionCommandC:
            return GlobalHotkeyConfig(keyCode: base.keyCode, modifiers: base.modifiers | 256)   // cmdKey
        }
    }
}

/// Result of attempting to register a global hotkey.
public enum GlobalHotkeyStatus: Equatable, Sendable {
    case disabled
    case registered
    case conflict(code: Int32)
    case failed(code: Int32)

    /// Something the user should fix.
    public var isProblem: Bool {
        switch self {
        case .conflict, .failed: return true
        case .disabled, .registered: return false
        }
    }

    public var message: String {
        switch self {
        case .disabled:
            return "Global shortcut disabled."
        case .registered:
            return "Global shortcut active."
        case .conflict:
            return "Shortcut is already in use by another app. Choose a different one."
        case .failed(let code):
            return "Could not register shortcut (error \(code))."
        }
    }
}
