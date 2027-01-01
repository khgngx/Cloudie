import Carbon.HIToolbox
import CloudieCore
import Foundation

/// Registers a system-wide keyboard shortcut using Carbon's `RegisterEventHotKey`
/// with no external dependencies and no Accessibility permission required.
@MainActor
final class GlobalHotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let onTrigger: () -> Void

    private static let signature: OSType = 0x434C4449 // 'CLDI'
    private static let hotKeyID: UInt32 = 1

    private(set) var status: GlobalHotkeyStatus = .disabled

    init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
    }

    deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
    }

    @discardableResult
    func register(_ config: GlobalHotkeyConfig) -> GlobalHotkeyStatus {
        unregister()
        guard config.isEnabled else {
            status = .disabled
            return status
        }

        if eventHandlerRef == nil {
            var eventType = EventTypeSpec(
                eventClass: OSType(kEventClassKeyboard),
                eventKind: UInt32(kEventHotKeyPressed)
            )
            let userData = Unmanaged.passUnretained(self).toOpaque()
            let installStatus = InstallEventHandler(
                GetApplicationEventTarget(),
                { _, event, userData -> OSStatus in
                    guard let userData, let event else { return OSStatus(eventNotHandledErr) }
                    var hotKeyID = EventHotKeyID()
                    let err = GetEventParameter(
                        event,
                        EventParamName(kEventParamDirectObject),
                        EventParamType(typeEventHotKeyID),
                        nil,
                        MemoryLayout<EventHotKeyID>.size,
                        nil,
                        &hotKeyID
                    )
                    guard err == noErr, hotKeyID.id == GlobalHotkeyManager.hotKeyID else {
                        return OSStatus(eventNotHandledErr)
                    }
                    let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                    Task { @MainActor in manager.onTrigger() }
                    return noErr
                },
                1,
                &eventType,
                userData,
                &eventHandlerRef
            )
            guard installStatus == noErr else {
                status = .failed(code: installStatus)
                return status
            }
        }

        let id = EventHotKeyID(signature: Self.signature, id: Self.hotKeyID)
        var ref: EventHotKeyRef?
        let registerStatus = RegisterEventHotKey(
            config.keyCode,
            config.modifiers,
            id,
            GetApplicationEventTarget(),
            // Without this option macOS lets two apps share a shortcut and never reports it.
            OptionBits(kEventHotKeyExclusive),
            &ref
        )

        if registerStatus == noErr {
            hotKeyRef = ref
            status = .registered
        } else if registerStatus == OSStatus(eventHotKeyExistsErr) {
            status = .conflict(code: registerStatus)
        } else {
            status = .failed(code: registerStatus)
        }
        return status
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        status = .disabled
    }
}
