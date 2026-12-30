import AppKit
import HotKey
import os.log

private let logger = Logger(subsystem: "com.speechdock", category: "HotKey")

protocol HotKeyServiceDelegate: AnyObject {
    func hotKeyPressed()
    func ttsHotKeyPressed()
    func ocrHotKeyPressed()
    func subtitleHotKeyPressed()
    func commandPaletteHotKeyPressed()
    func quickTranscriptionHotKeyPressed()
}

@Observable
final class HotKeyService {
    private(set) var registrationErrors: [String: String] = [:]
    private var sttHotKey: RegisteredHotKey?
    private var ttsHotKey: RegisteredHotKey?
    private var ocrHotKey: RegisteredHotKey?
    private var subtitleHotKey: RegisteredHotKey?
    private var commandPaletteHotKey: RegisteredHotKey?
    private var quickTranscriptionHotKey: RegisteredHotKey?
    private var isLoadingShortcuts = false

    weak var delegate: HotKeyServiceDelegate?

    var sttKeyCombo: KeyCombo {
        didSet {
            guard !isLoadingShortcuts else { return }
            saveShortcuts()
            registerAllHotKeys()
        }
    }

    var ttsKeyCombo: KeyCombo {
        didSet {
            guard !isLoadingShortcuts else { return }
            saveShortcuts()
            registerAllHotKeys()
        }
    }

    var ocrKeyCombo: KeyCombo {
        didSet {
            guard !isLoadingShortcuts else { return }
            saveShortcuts()
            registerAllHotKeys()
        }
    }

    var subtitleKeyCombo: KeyCombo {
        didSet {
            guard !isLoadingShortcuts else { return }
            saveShortcuts()
            registerAllHotKeys()
        }
    }

    var commandPaletteKeyCombo: KeyCombo {
        didSet {
            guard !isLoadingShortcuts else { return }
            saveShortcuts()
            registerAllHotKeys()
        }
    }

    var quickTranscriptionKeyCombo: KeyCombo {
        didSet {
            guard !isLoadingShortcuts else { return }
            saveShortcuts()
            registerAllHotKeys()
        }
    }

    init() {
        // Load saved shortcuts or use defaults
        self.sttKeyCombo = KeyCombo.sttDefault
        self.ttsKeyCombo = KeyCombo.ttsDefault
        self.ocrKeyCombo = KeyCombo.ocrDefault
        self.subtitleKeyCombo = KeyCombo.subtitleDefault
        self.commandPaletteKeyCombo = KeyCombo.commandPaletteDefault
        self.quickTranscriptionKeyCombo = KeyCombo.quickTranscriptionDefault
        loadShortcuts()
    }

    /// Looks again at what stands in each shortcut's way; macOS shortcuts change in System Settings.
    func refreshProblems() {
        let hotKeys = ["Transcription": sttHotKey, "Speak Selected Text": ttsHotKey, "Speak Text on Screen": ocrHotKey,
                       "Subtitles": subtitleHotKey, "Command Palette": commandPaletteHotKey,
                       "Record with Floating Mic": quickTranscriptionHotKey]
        for (name, hotKey) in hotKeys where registrationErrors[name] != hotKey?.problem {
            registrationErrors[name] = hotKey?.problem
        }
    }

    func registerHotKey() {
        // Remove existing hotkey
        sttHotKey = nil

        // Create new hotkey
        sttHotKey = RegisteredHotKey(keyCode: sttKeyCombo.key.carbonKeyCode, modifiers: sttKeyCombo.modifiers.carbonFlags)
        registrationErrors["Transcription"] = sttHotKey?.problem
        logger.info("STT HotKey registered: \(self.sttKeyCombo.displayString)")

        sttHotKey?.keyDownHandler = { [weak self] in
            logger.info("STT HotKey pressed!")
            self?.delegate?.hotKeyPressed()
        }
    }

    func registerTTSHotKey() {
        // Remove existing hotkey
        ttsHotKey = nil

        // Create new hotkey
        ttsHotKey = RegisteredHotKey(keyCode: ttsKeyCombo.key.carbonKeyCode, modifiers: ttsKeyCombo.modifiers.carbonFlags)
        registrationErrors["Speak Selected Text"] = ttsHotKey?.problem
        logger.info("TTS HotKey registered: \(self.ttsKeyCombo.displayString)")

        ttsHotKey?.keyDownHandler = { [weak self] in
            logger.info("TTS HotKey pressed!")
            self?.delegate?.ttsHotKeyPressed()
        }
    }

    func registerOCRHotKey() {
        // Remove existing hotkey
        ocrHotKey = nil

        // Create new hotkey
        ocrHotKey = RegisteredHotKey(keyCode: ocrKeyCombo.key.carbonKeyCode, modifiers: ocrKeyCombo.modifiers.carbonFlags)
        registrationErrors["Speak Text on Screen"] = ocrHotKey?.problem
        logger.info("OCR HotKey registered: \(self.ocrKeyCombo.displayString)")

        ocrHotKey?.keyDownHandler = { [weak self] in
            logger.info("OCR HotKey pressed!")
            self?.delegate?.ocrHotKeyPressed()
        }
    }

    func registerSubtitleHotKey() {
        // Remove existing hotkey
        subtitleHotKey = nil

        // Create new hotkey
        subtitleHotKey = RegisteredHotKey(keyCode: subtitleKeyCombo.key.carbonKeyCode, modifiers: subtitleKeyCombo.modifiers.carbonFlags)
        registrationErrors["Subtitles"] = subtitleHotKey?.problem
        logger.info("Subtitle HotKey registered: \(self.subtitleKeyCombo.displayString)")

        subtitleHotKey?.keyDownHandler = { [weak self] in
            logger.info("Subtitle HotKey pressed!")
            self?.delegate?.subtitleHotKeyPressed()
        }
    }

    func registerCommandPaletteHotKey() {
        commandPaletteHotKey = nil

        commandPaletteHotKey = RegisteredHotKey(keyCode: commandPaletteKeyCombo.key.carbonKeyCode, modifiers: commandPaletteKeyCombo.modifiers.carbonFlags)
        registrationErrors["Command Palette"] = commandPaletteHotKey?.problem
        logger.info("Command palette HotKey registered: \(self.commandPaletteKeyCombo.displayString)")

        commandPaletteHotKey?.keyDownHandler = { [weak self] in
            logger.info("Command palette HotKey pressed!")
            self?.delegate?.commandPaletteHotKeyPressed()
        }
    }

    func registerQuickTranscriptionHotKey() {
        quickTranscriptionHotKey = nil

        quickTranscriptionHotKey = RegisteredHotKey(keyCode: quickTranscriptionKeyCombo.key.carbonKeyCode, modifiers: quickTranscriptionKeyCombo.modifiers.carbonFlags)
        registrationErrors["Record with Floating Mic"] = quickTranscriptionHotKey?.problem
        logger.info("QuickTranscription HotKey registered: \(self.quickTranscriptionKeyCombo.displayString)")

        quickTranscriptionHotKey?.keyDownHandler = { [weak self] in
            logger.info("QuickTranscription HotKey pressed!")
            self?.delegate?.quickTranscriptionHotKeyPressed()
        }
    }

    func registerAllHotKeys() {
        unregisterAllHotKeys()
        registerHotKey()
        registerTTSHotKey()
        registerOCRHotKey()
        registerSubtitleHotKey()
        registerCommandPaletteHotKey()
        registerQuickTranscriptionHotKey()
    }

    func unregisterAllHotKeys() {
        sttHotKey = nil
        ttsHotKey = nil
        ocrHotKey = nil
        subtitleHotKey = nil
        commandPaletteHotKey = nil
        quickTranscriptionHotKey = nil
    }

    // MARK: - Persistence

    private func loadShortcuts() {
        isLoadingShortcuts = true
        defer { isLoadingShortcuts = false }

        let defaults = UserDefaults.standard

        // Load STT shortcut
        if let sttKeyCode = defaults.object(forKey: "sttKeyCode") as? UInt32,
           let sttModifiers = defaults.object(forKey: "sttModifiers") as? UInt,
           let key = Key(carbonKeyCode: sttKeyCode) {
            sttKeyCombo = KeyCombo(key: key, modifiers: NSEvent.ModifierFlags(rawValue: sttModifiers))
        }

        // Load TTS shortcut
        if let ttsKeyCode = defaults.object(forKey: "ttsKeyCode") as? UInt32,
           let ttsModifiers = defaults.object(forKey: "ttsModifiers") as? UInt,
           let key = Key(carbonKeyCode: ttsKeyCode) {
            ttsKeyCombo = KeyCombo(key: key, modifiers: NSEvent.ModifierFlags(rawValue: ttsModifiers))
        }

        // Load OCR shortcut
        if let ocrKeyCode = defaults.object(forKey: "ocrKeyCode") as? UInt32,
           let ocrModifiers = defaults.object(forKey: "ocrModifiers") as? UInt,
           let key = Key(carbonKeyCode: ocrKeyCode) {
            ocrKeyCombo = KeyCombo(key: key, modifiers: NSEvent.ModifierFlags(rawValue: ocrModifiers))
        }

        // Load Subtitle shortcut
        if let subtitleKeyCode = defaults.object(forKey: "subtitleKeyCode") as? UInt32,
           let subtitleModifiers = defaults.object(forKey: "subtitleModifiers") as? UInt,
           let key = Key(carbonKeyCode: subtitleKeyCode) {
            subtitleKeyCombo = KeyCombo(key: key, modifiers: NSEvent.ModifierFlags(rawValue: subtitleModifiers))
        }

        // Load command palette shortcut
        if let hudKeyCode = defaults.object(forKey: "shortcutHUDKeyCode") as? UInt32,
           let hudModifiers = defaults.object(forKey: "shortcutHUDModifiers") as? UInt,
           let key = Key(carbonKeyCode: hudKeyCode) {
            commandPaletteKeyCombo = KeyCombo(key: key, modifiers: NSEvent.ModifierFlags(rawValue: hudModifiers))
        }

        // Load QuickTranscription shortcut
        if let quickKeyCode = defaults.object(forKey: "quickTranscriptionKeyCode") as? UInt32,
           let quickModifiers = defaults.object(forKey: "quickTranscriptionModifiers") as? UInt,
           let key = Key(carbonKeyCode: quickKeyCode) {
            quickTranscriptionKeyCombo = KeyCombo(key: key, modifiers: NSEvent.ModifierFlags(rawValue: quickModifiers))
        }
    }

    private func saveShortcuts() {
        let defaults = UserDefaults.standard

        // Save STT shortcut
        defaults.set(sttKeyCombo.key.carbonKeyCode, forKey: "sttKeyCode")
        defaults.set(sttKeyCombo.modifiers.rawValue, forKey: "sttModifiers")

        // Save TTS shortcut
        defaults.set(ttsKeyCombo.key.carbonKeyCode, forKey: "ttsKeyCode")
        defaults.set(ttsKeyCombo.modifiers.rawValue, forKey: "ttsModifiers")

        // Save OCR shortcut
        defaults.set(ocrKeyCombo.key.carbonKeyCode, forKey: "ocrKeyCode")
        defaults.set(ocrKeyCombo.modifiers.rawValue, forKey: "ocrModifiers")

        // Save Subtitle shortcut
        defaults.set(subtitleKeyCombo.key.carbonKeyCode, forKey: "subtitleKeyCode")
        defaults.set(subtitleKeyCombo.modifiers.rawValue, forKey: "subtitleModifiers")

        // Save command palette shortcut
        defaults.set(commandPaletteKeyCombo.key.carbonKeyCode, forKey: "shortcutHUDKeyCode")
        defaults.set(commandPaletteKeyCombo.modifiers.rawValue, forKey: "shortcutHUDModifiers")

        // Save QuickTranscription shortcut
        defaults.set(quickTranscriptionKeyCombo.key.carbonKeyCode, forKey: "quickTranscriptionKeyCode")
        defaults.set(quickTranscriptionKeyCombo.modifiers.rawValue, forKey: "quickTranscriptionModifiers")
    }
}

struct KeyCombo: Equatable {
    let key: Key
    let modifiers: NSEvent.ModifierFlags

    var displayString: String {
        var parts: [String] = []
        if modifiers.contains(.control) { parts.append("⌃") }
        if modifiers.contains(.option) { parts.append("⌥") }
        if modifiers.contains(.shift) { parts.append("⇧") }
        if modifiers.contains(.command) { parts.append("⌘") }

        // Get key name
        let keyName: String
        switch key {
        case .space: keyName = "Space"
        case .return: keyName = "↩"
        case .tab: keyName = "⇥"
        case .escape: keyName = "⎋"
        case .delete: keyName = "⌫"
        case .upArrow: keyName = "↑"
        case .downArrow: keyName = "↓"
        case .leftArrow: keyName = "←"
        case .rightArrow: keyName = "→"
        default: keyName = key.description.uppercased()
        }

        parts.append(keyName)
        return parts.joined()
    }

    static let sttDefault = KeyCombo(key: .r, modifiers: [.control, .option])
    static let ttsDefault = KeyCombo(key: .t, modifiers: [.control, .option])
    static let ocrDefault = KeyCombo(key: .o, modifiers: [.control, .option, .shift])
    static let subtitleDefault = KeyCombo(key: .s, modifiers: [.control, .option])
    static let commandPaletteDefault = KeyCombo(key: .slash, modifiers: [.control, .option])
    static let quickTranscriptionDefault = KeyCombo(key: .m, modifiers: [.control, .option])
}

// MARK: - Shortcut Recorder View

import SwiftUI

struct ShortcutRecorderView: View {
    let title: String
    @Binding var keyCombo: KeyCombo
    @State private var isRecording = false

    var body: some View {
        HStack {
            Text(title)

            Spacer()

            Button(action: {
                isRecording.toggle()
            }) {
                if isRecording {
                    Text(NSLocalizedString("Press shortcut...", comment: "Shortcut recorder"))
                        .foregroundColor(.accentColor)
                        .frame(minWidth: 120)
                } else {
                    Text(keyCombo.displayString)
                        .frame(minWidth: 120)
                }
            }
            .buttonStyle(.bordered)
            .background(
                ShortcutRecorderEventHandler(
                    isRecording: $isRecording,
                    keyCombo: $keyCombo
                )
            )
        }
    }
}

struct ShortcutRecorderEventHandler: NSViewRepresentable {
    @Binding var isRecording: Bool
    @Binding var keyCombo: KeyCombo

    func makeNSView(context: Context) -> ShortcutRecorderNSView {
        let view = ShortcutRecorderNSView()
        view.onKeyDown = { event in
            guard isRecording else { return false }

            // Require at least one modifier
            let modifiers = event.modifierFlags.intersection([.command, .option, .shift, .control])
            guard !modifiers.isEmpty else { return false }

            // Get key from event
            if let key = Key(carbonKeyCode: UInt32(event.keyCode)) {
                keyCombo = KeyCombo(key: key, modifiers: modifiers)
                isRecording = false
                return true
            }

            return false
        }
        return view
    }

    func updateNSView(_ nsView: ShortcutRecorderNSView, context: Context) {
        nsView.isRecording = isRecording
    }
}

class ShortcutRecorderNSView: NSView {
    var onKeyDown: ((NSEvent) -> Bool)?
    var isRecording = false {
        didSet {
            if isRecording {
                window?.makeFirstResponder(self)
            }
        }
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if let onKeyDown = onKeyDown, onKeyDown(event) {
            return
        }
        super.keyDown(with: event)
    }

    override func flagsChanged(with event: NSEvent) {
        // Cancel recording if Escape is pressed
        if event.keyCode == 53 { // Escape key code
            isRecording = false
        }
        super.flagsChanged(with: event)
    }
}
