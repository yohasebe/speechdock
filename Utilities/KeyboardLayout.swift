import AppKit
import Carbon

enum KeyboardLayout {
    /// The Latin character a key types in the user's layout, also while an input
    /// method or a layout of another script is on.
    static func latinCharacter(for event: NSEvent) -> Character? {
        latinCharacter(keyCode: event.keyCode, shift: event.modifierFlags.contains(.shift))
            ?? event.charactersIgnoringModifiers?.first
    }

    static func latinCharacter(keyCode: UInt16, shift: Bool) -> Character? {
        guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        let data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes { bytes in
            UCKeyTranslate(bytes.bindMemory(to: UCKeyboardLayout.self).baseAddress, keyCode, UInt16(kUCKeyActionDown),
                           shift ? UInt32(shiftKey >> 8) : 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask),
                           &deadKeys, characters.count, &length, &characters)
        }
        guard status == noErr, length > 0 else { return nil }
        return String(utf16CodeUnits: characters, count: length).first
    }
}
