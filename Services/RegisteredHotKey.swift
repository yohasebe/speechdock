import AppKit
import Carbon

/// Owns the Carbon registration so failures are observable by the settings UI.
final class RegisteredHotKey {
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private(set) var status: OSStatus = noErr
    var keyDownHandler: (() -> Void)?

    /// Why the shortcut may not work, for the settings. macOS does not tell about other apps.
    var problem: String? {
        if status != noErr {
            return String(format: NSLocalizedString("Shortcut could not be registered (error %d). Choose another combination.", comment: "Hotkey registration error"), status)
        }
        if isUsedByMacOS {
            return NSLocalizedString("Also used by macOS. Choose another combination, or turn it off in System Settings > Keyboard > Keyboard Shortcuts.", comment: "Hotkey conflict with macOS")
        }
        return nil
    }

    private let keyCode: UInt32
    private let modifiers: UInt32

    private var isUsedByMacOS: Bool {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let shortcuts = list?.takeRetainedValue() as? [[String: Any]] else { return false }
        return shortcuts.contains {
            $0[kHISymbolicHotKeyEnabled as String] as? Bool == true
                && ($0[kHISymbolicHotKeyCode as String] as? NSNumber)?.uint32Value == keyCode
                && ($0[kHISymbolicHotKeyModifiers as String] as? NSNumber)?.uint32Value == modifiers
        }
    }

    init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        status = InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            guard let event, let context else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                    MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID) == noErr,
                  hotKeyID.signature == 0x5344434b else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<RegisteredHotKey>.fromOpaque(context).takeUnretainedValue()
            guard hotKeyID.id == owner.identifier else { return OSStatus(eventNotHandledErr) }
            owner.keyDownHandler?()
            return noErr
        }, 1, &event, pointer, &handler)
        guard status == noErr else { return }
        status = RegisterEventHotKey(keyCode, modifiers, EventHotKeyID(signature: 0x5344434b, id: identifier),
                                    GetApplicationEventTarget(), 0, &reference)
    }

    private static var nextID: UInt32 = 0
    private let identifier: UInt32 = { RegisteredHotKey.nextID &+= 1; return RegisteredHotKey.nextID }()
    deinit {
        if let reference { UnregisterEventHotKey(reference) }
        if let handler { RemoveEventHandler(handler) }
    }
}
