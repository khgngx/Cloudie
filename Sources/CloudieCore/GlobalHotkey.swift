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

/// Result of attempting to register a global hotkey.
public enum GlobalHotkeyStatus: Equatable, Sendable {
    case disabled
    case registered
    case conflict(code: Int32)
    case failed(code: Int32)

    public var message: String {
        switch self {
        case .disabled:
            return "Global shortcut disabled."
        case .registered:
            return "Global shortcut active."
        case .conflict:
            return "Shortcut is already in use by another app."
        case .failed(let code):
            return "Could not register shortcut (error \(code))."
        }
    }
}
