import AppKit
import HotKey
import SwiftUI

/// The menu of the menu bar item. It is filled each time it opens, so every
/// title says what choosing it does now.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    let menu = NSMenu()
    private weak var appState: AppState?

    init(appState: AppState) {
        self.appState = appState
        super.init()
        menu.autoenablesItems = false
        menu.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let appState else { return }
        appState.updatePermissionStatus()
        menu.removeAllItems()
        if appState.selectedAudioInputSourceType == .microphone && !appState.hasMicrophonePermission {
            add(NSLocalizedString("Allow Microphone Access...", comment: "Menu item"), symbol: "mic.slash.fill", tile: Palette.recording) { Self.allowMicrophone() }
            menu.addItem(.separator())
        }
        addTranscriptionItems(appState)
        addFileItems(appState)
        menu.addItem(.separator())
        addSpeechItems(appState)
        menu.addItem(.separator())
        addDisplayItems(appState)
        menu.addItem(.separator())
        addAppItems()
    }

    // MARK: - Items

    private func addTranscriptionItems(_ appState: AppState) {
        let keys = appState.hotKeyService
        // A recording is stopped from the item that matches where it was started.
        let isPanelRecording = appState.isPanelRecording
        let isQuickRecording = appState.isQuickRecording
        let isBusy = appState.isTranscriptionBusy
        let stopRecording = NSLocalizedString("Stop Recording", comment: "Menu item")

        add(isPanelRecording ? stopRecording : NSLocalizedString("Transcription", comment: "Menu item"),
            symbol: isPanelRecording ? "stop.fill" : "mic.fill", tile: Palette.recording,
            keys: keys?.sttKeyCombo,
            isEnabled: !isBusy || isPanelRecording) { appState.toggleRecording() }
        add(isQuickRecording ? stopRecording : NSLocalizedString("Record with Floating Mic", comment: "Menu item"),
            symbol: isQuickRecording ? "stop.fill" : "mic.badge.plus", tile: Palette.recording,
            keys: keys?.quickTranscriptionKeyCombo,
            isEnabled: !isBusy || isQuickRecording) { appState.toggleQuickTranscription() }
    }

    private func addSpeechItems(_ appState: AppState) {
        let keys = appState.hotKeyService
        switch appState.ttsState {
        case .speaking, .paused, .loading:
            add(NSLocalizedString("Stop Speaking", comment: "Menu item"), symbol: "stop.fill", tile: Palette.accent, keys: keys?.ttsKeyCombo) { appState.stopTTS() }
        case .idle, .error:
            add(NSLocalizedString("Speak Selected Text", comment: "Menu item"), symbol: "speaker.wave.2.fill", tile: Palette.accent, keys: keys?.ttsKeyCombo,
                isEnabled: !appState.isFloatingMicBusy) {
                appState.startTTS(frontmostApp: NSWorkspace.shared.frontmostApplication)
            }
        }
        add(NSLocalizedString("Speak Text on Screen...", comment: "Menu item"),
            symbol: "text.viewfinder", tile: Palette.accent,
            keys: keys?.ocrKeyCombo,
            isEnabled: !appState.isFloatingMicBusy && !appState.ocrCoordinator.isSelecting && !appState.ocrCoordinator.isProcessing) { appState.startOCR() }
    }

    private func addDisplayItems(_ appState: AppState) {
        add(NSLocalizedString("Subtitles", comment: "Menu item"),
            symbol: "captions.bubble.fill", tile: Palette.violet,
            keys: appState.hotKeyService?.subtitleKeyCombo,
            isOn: appState.subtitleModeEnabled) { appState.toggleSubtitleMode() }
        add(NSLocalizedString("Show Floating Mic", comment: "Menu item"),
            symbol: "pip", tile: Palette.violet,
            isOn: appState.showFloatingMicButton) { appState.toggleFloatingMicButton() }
    }

    private func addFileItems(_ appState: AppState) {
        let provider = appState.selectedRealtimeProvider
        let file = add(NSLocalizedString("Transcribe Audio File...", comment: "Menu item"),
                       symbol: "waveform", tile: Palette.recording,
                       isEnabled: provider.supportsFileTranscription && !appState.isTranscriptionBusy) {
            appState.openAudioFileForTranscription()
        }
        file.toolTip = provider.fileTranscriptionDescription

        let history = NSMenuItem(title: NSLocalizedString("Transcription History", comment: "Menu item"), action: nil, keyEquivalent: "")
        let entries = TranscriptionHistoryService.shared.allEntries
        Self.setImage(SymbolTile.image(symbol: "clock", color: Palette.recording), of: history)
        let hasUnreadable = TranscriptionHistoryService.shared.hasUnreadableFiles
        history.isEnabled = !entries.isEmpty || hasUnreadable
        history.submenu = historyMenu(entries, appState: appState)
        history.isHidden = entries.isEmpty && !hasUnreadable && TranscriptionHistoryService.shared.limit == 0
        menu.addItem(history)
    }

    private func historyMenu(_ entries: [TranscriptionHistoryEntry], appState: AppState) -> NSMenu {
        let submenu = NSMenu()
        submenu.autoenablesItems = false
        let canOpen = !appState.isTranscriptionBusy
        if !canOpen {
            let reason = NSMenuItem(title: NSLocalizedString("Available after the transcription ends", comment: "Menu item"),
                                    action: nil, keyEquivalent: "")
            reason.isEnabled = false
            submenu.addItem(reason)
        }
        var day: Date?
        for entry in entries {
            let entryDay = Calendar.current.startOfDay(for: entry.date)
            if entryDay != day {
                day = entryDay
                submenu.addItem(.sectionHeader(title: entry.formattedDay))
            }
            let item = ActionMenuItem(title: "\(entry.formattedTime)  \(entry.preview)") { appState.openHistoryEntry(entry) }
            item.toolTip = "\(entry.formattedDate), \(entry.provider)"
            item.isEnabled = canOpen
            submenu.addItem(item)
        }
        submenu.addItem(.separator())
        submenu.addItem(ActionMenuItem(title: NSLocalizedString("Clear History...", comment: "Menu item")) {
            NSApp.activate(ignoringOtherApps: true)
            guard HistoryAlert.confirmDeletion(count: entries.count, includesUnreadable: TranscriptionHistoryService.shared.hasUnreadableFiles) else { return }
            // Only what was counted; a transcription saved meanwhile stays.
            HistoryAlert.reportingDeletionFailure { try TranscriptionHistoryService.shared.delete(entries) }
        })
        return submenu
    }

    private func addAppItems() {
        let settings = add(NSLocalizedString("Settings...", comment: "Menu item"), symbol: "gearshape.fill", tile: Palette.slate) { WindowManager.shared.openSettingsWindow() }
        settings.keyEquivalent = ","
        add(NSLocalizedString("Check for Updates...", comment: "Menu item"), symbol: "arrow.triangle.2.circlepath", tile: Palette.slate,
            isEnabled: SparkleUpdater.shared.canCheckForUpdates) { SparkleUpdater.shared.checkForUpdates() }
        add(NSLocalizedString("SpeechDock Help", comment: "Menu item"), symbol: "questionmark", tile: Palette.slate) { Self.openHelp() }
        menu.addItem(.separator())
        add(NSLocalizedString("Quit SpeechDock", comment: "Menu item"), symbol: "power", tile: Palette.slate) {
            (NSApp.delegate as? AppDelegate)?.isExplicitQuit = true
            NSApp.terminate(nil)
        }
    }

    @discardableResult
    private func add(_ title: String, symbol: String, tile: Color, keys: KeyCombo? = nil, isOn: Bool = false, isEnabled: Bool = true,
                     action: @escaping @MainActor () -> Void) -> NSMenuItem {
        let item = ActionMenuItem(title: title, handler: action)
        item.isEnabled = isEnabled
        Self.setImage(SymbolTile.image(symbol: symbol, color: tile), of: item)
        item.state = isOn ? .on : .off
        if let keys, let equivalent = keys.menuKeyEquivalent {
            item.keyEquivalent = equivalent
            item.keyEquivalentModifierMask = keys.modifiers.intersection([.command, .option, .control, .shift])
        }
        menu.addItem(item)
        return item
    }

    /// macOS 27 hides menu images unless an item asks for them. The property is set by
    /// name because the app is also built with earlier SDKs.
    private static func setImage(_ image: NSImage?, of item: NSMenuItem) {
        item.image = image
        if item.responds(to: Selector(("setPreferredImageVisibility:"))) {
            item.setValue(1, forKey: "preferredImageVisibility")  // NSMenuItem.ImageVisibility.visible
        }
    }

    // MARK: - Actions

    private static func allowMicrophone() {
        let service = PermissionService.shared
        // macOS lists an app under Microphone only after it has asked once,
        // so ask first; Settings is only useful after a denial.
        if service.microphoneStatus == .notRequested {
            Task { await service.requestMicrophone() }
        } else {
            service.openMicrophoneSettings()
        }
    }

    private static func openHelp() {
        let isJapanese = Locale.preferredLanguages.first?.hasPrefix("ja") == true
        let page = isJapanese ? "index_ja.html" : ""
        if let url = URL(string: "https://yohasebe.github.io/speechdock/\(page)") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// A menu item that runs a closure.
private final class ActionMenuItem: NSMenuItem {
    private let handler: @MainActor () -> Void

    init(title: String, handler: @escaping @MainActor () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(run), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    @objc private func run() {
        MainActor.assumeIsolated { handler() }
    }
}

extension KeyCombo {
    private static let functionKeys: [Key] = [
        .f1, .f2, .f3, .f4, .f5, .f6, .f7, .f8, .f9, .f10,
        .f11, .f12, .f13, .f14, .f15, .f16, .f17, .f18, .f19, .f20
    ]

    /// The key as a menu shows it, or nil for a key a menu cannot show.
    var menuKeyEquivalent: String? {
        func function(_ code: Int) -> String? { UnicodeScalar(code).map { String(Character($0)) } }
        switch key {
        case .space: return " "
        case .return: return "\r"
        case .tab: return "\t"
        case .escape: return "\u{1B}"
        case .delete: return "\u{8}"
        case .upArrow: return function(NSUpArrowFunctionKey)
        case .downArrow: return function(NSDownArrowFunctionKey)
        case .leftArrow: return function(NSLeftArrowFunctionKey)
        case .rightArrow: return function(NSRightArrowFunctionKey)
        case .quote: return "'"
        default:
            let name = key.description
            if name.count == 1, name.unicodeScalars.allSatisfy(\.isASCII) { return name.lowercased() }
            return Self.functionKeys.firstIndex(of: key).flatMap { function(NSF1FunctionKey + $0) }
        }
    }
}
