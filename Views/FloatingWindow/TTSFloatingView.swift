import SwiftUI

/// TTS state for the speech panel
enum TTSState: Equatable {
    case idle
    case speaking
    case paused
    case loading
    case error(String)
}

struct TTSFloatingView: View {
    @Bindable var appState: AppState

    @State private var editableText: String
    @State private var forceTextUpdate = false  // Force text view update (for hotkey captures)
    @State private var outputDevices: [AudioOutputDevice] = []
    @ObservedObject private var shortcuts = ShortcutSettingsManager.shared

    init(appState: AppState) {
        self.appState = appState
        self._editableText = State(initialValue: appState.ttsText)
    }

    private var isSpeakingOrLoading: Bool { appState.ttsState == .speaking || appState.ttsState == .loading }

    /// The text is read-only (but scrolls) while it is spoken, translated or a translation.
    private var isEditorDisabled: Bool {
        isSpeakingOrLoading || appState.ttsState == .paused || appState.isSavingAudio
            || appState.translationState.isTranslating || appState.translationState.isTranslated
    }

    /// The original text while a translation is shown, so translating again starts from it.
    private var textToTranslate: String {
        appState.translationState.isTranslated && !appState.originalTextBeforeTranslation.isEmpty
            ? appState.originalTextBeforeTranslation : editableText
    }

    private var prompt: PanelPrompt? {
        guard editableText.isEmpty, !isSpeakingOrLoading else { return nil }
        let keys = (appState.hotKeyService?.ttsKeyCombo ?? .ttsDefault).displayString
        return PanelPrompt(title: "Listen to any text", keys: keys, action: "speaks text selected in another app",
                           note: PermissionService.shared.accessibilityGranted
                               ? "You can also type here or drop a text file."
                               : "To use it, allow it in Settings > General. You can also type here or drop a text file.")
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelTextArea(text: editableText, prompt: prompt) { notice } editor: {
                ScrollableTextView(
                    text: $editableText,
                    isEditable: !isEditorDisabled,
                    fontSize: CGFloat(appState.panelTextFontSize),
                    forceTextUpdate: forceTextUpdate,
                    handlesTextFileDrop: true
                )
            }
            footer
        }
        .frame(minWidth: 600, maxWidth: .infinity, minHeight: 220, maxHeight: .infinity)
        .background(Palette.window)
        .background { PanelHiddenShortcuts(appState: appState) }
        .toolbar { toolbar }
        .onChange(of: appState.panelStaysInFront, initial: true) { _, value in WindowLevelCoordinator.shared.panelStaysInFront = value }
        .onDrop(of: [.fileURL], isTargeted: nil, perform: importTextFiles)
        .onAppear {
            editableText = appState.ttsText
            loadOutputDevices()
        }
        .onReceive(NotificationCenter.default.publisher(for: AudioOutputManager.devicesDidChangeNotification)) { _ in loadOutputDevices() }
        .onChange(of: appState.ttsText) { _, newValue in showText(newValue) }
        .onChange(of: appState.speechTextRevision) { _, _ in showText(appState.ttsText) }
        .onChange(of: textToTranslate, initial: true) { _, newValue in appState.speechPanelText = newValue }
        .onChange(of: appState.translationState) { oldState, newState in
            switch newState {
            case .translated(let translatedText):
                // Resign first responder to allow text update through ScrollableTextView
                NSApp.keyWindow?.makeFirstResponder(nil)
                editableText = translatedText
            case .idle where oldState.isTranslated && !appState.originalTextBeforeTranslation.isEmpty:
                NSApp.keyWindow?.makeFirstResponder(nil)
                editableText = appState.originalTextBeforeTranslation
            default:
                break
            }
        }
    }

    // MARK: - Parts

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            TTSVoiceMenu(appState: appState)
                .disabled(isSpeakingOrLoading)
            PanelValueMenu(name: NSLocalizedString("Provider", comment: "Panel setting"), symbol: "cpu", value: appState.selectedTTSProvider.rawValue) {
                PanelChoices(name: NSLocalizedString("Provider", comment: "Panel setting"),
                             selection: $appState.selectedTTSProvider,
                             choices: TTSProvider.allCases
                                .filter { appState.apiKeyManager.canUse(keyName: $0.envKeyName) }
                                .map { ($0, $0.rawValue) })
            }
            .disabled(isSpeakingOrLoading)
            // Speed can change while speaking.
            TTSSpeedMenu(appState: appState)
                .disabled(appState.ttsState == .loading)
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Menu("Audio Output") {
                    PanelChoices(name: NSLocalizedString("Audio Output", comment: "Panel setting"),
                                 selection: $appState.selectedAudioOutputDeviceUID,
                                 choices: outputDevices.map { ($0.uid, $0.name) })
                }
                .disabled(isSpeakingOrLoading)
                if let voiceTagGuide {
                    Link("Voice Tags for Expression", destination: voiceTagGuide)
                }
                Divider()
                PanelTextMenuItems(appState: appState, hasText: !editableText.isEmpty, canEdit: !isEditorDisabled) {
                    editableText = ""
                    appState.ttsText = ""
                }
            } label: {
                Label("More", systemImage: "ellipsis")
            }
            .menuIndicator(.hidden)
        }
    }

    /// The provider's guide to the tags its voices understand, if they do.
    private var voiceTagGuide: URL? {
        switch appState.selectedTTSProvider {
        case .gemini: return URL(string: "https://ai.google.dev/gemini-api/docs/speech-generation")
        case .grok: return URL(string: "https://docs.x.ai/developers/model-capabilities/audio/text-to-speech")
        case .elevenLabs where appState.selectedTTSModel == "eleven_v3":
            return URL(string: "https://elevenlabs.io/docs/best-practices/prompting")
        default: return nil
        }
    }

    @ViewBuilder
    private var notice: some View {
        if case .error(let message) = appState.ttsState {
            PanelNotice(kind: .error, text: message, onClose: { appState.ttsState = .idle })
        } else if appState.ttsState == .loading {
            PanelNotice(kind: .progress, text: NSLocalizedString("Generating audio...", comment: "Panel status"))
        } else if appState.isSavingAudio {
            PanelNotice(kind: .progress, text: NSLocalizedString("Preparing the audio file...", comment: "Panel status"))
        } else if case .error(let message) = appState.translationState {
            PanelNotice(kind: .error, text: message, onClose: { appState.translationState = .idle })
        }
    }

    private var footer: some View {
        PanelFooter {
            // Controls stay in place while speaking, so the row does not move.
            TranslationControls(appState: appState, text: textToTranslate, applySameLanguageGuard: false)
                .disabled(isSpeakingOrLoading || appState.isSavingAudio)
        } main: {
            playbackControls
        } trailing: {
            PanelButton { appState.startOCR() } label: { Label("From Screen", systemImage: "text.viewfinder") }
                .help("\(NSLocalizedString("Capture Text on Screen", comment: "Panel action")) (\((appState.hotKeyService?.ocrKeyCombo ?? .ocrDefault).displayString))")
                .disabled(isSpeakingOrLoading)
            PanelButton {
                appState.ttsText = editableText
                appState.synthesizeAndSaveTTSAudio(editableText)
            } label: { Label("Save", systemImage: "square.and.arrow.down") }
                .applyCustomShortcut(shortcuts.shortcut(for: .ttsSave))
                .help(TranscriptionFloatingView.help("Save Audio...", shortcuts.shortcut(for: .ttsSave)))
                .disabled(editableText.isEmpty || !appState.canSpeakPanelText || isSpeakingOrLoading)
        }
    }

    /// Play and pause stay in the middle; stop sits beside them while there is speech.
    @ViewBuilder
    private var playbackControls: some View {
        switch appState.ttsState {
        case .idle, .error:
            RoundButton(title: "Speak", symbol: "play.fill", color: Palette.accent) {
                appState.ttsText = editableText
                appState.speakCurrentText()
            }
            .applyCustomShortcut(shortcuts.shortcut(for: .ttsSpeak))
            .help(TranscriptionFloatingView.help("Speak", shortcuts.shortcut(for: .ttsSpeak)))
            .disabled(editableText.isEmpty || !appState.canSpeakPanelText)
        case .loading:
            RoundButton(title: "Cancel", symbol: "stop.fill", color: Palette.accent, isActive: true) { appState.stopTTS() }
                .applyCustomShortcut(shortcuts.shortcut(for: .ttsStop))
                .help(TranscriptionFloatingView.help("Cancel", shortcuts.shortcut(for: .ttsStop)))
        case .speaking, .paused:
            let isPaused = appState.ttsState == .paused
            RoundButton(title: isPaused ? "Resume" : "Pause", symbol: isPaused ? "play.fill" : "pause.fill",
                        color: Palette.accent, isActive: !isPaused) { appState.pauseResumeTTS() }
                .applyCustomShortcut(shortcuts.shortcut(for: .ttsSpeak))
                .help(TranscriptionFloatingView.help(isPaused ? "Resume" : "Pause", shortcuts.shortcut(for: .ttsSpeak)))
                .disabled(isPaused && !appState.canSpeakPanelText)
                .overlay(alignment: .leading) {
                    Button { appState.stopTTS() } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 12))
                            .frame(width: 32, height: 32)
                            .background(Palette.control, in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .applyCustomShortcut(shortcuts.shortcut(for: .ttsStop))
                    .help(TranscriptionFloatingView.help("Stop Speaking", shortcuts.shortcut(for: .ttsStop)))
                    .accessibilityLabel("Stop Speaking")
                    .offset(x: -44)
                }
        }
    }

    private func loadOutputDevices() {
        outputDevices = AudioOutputManager.shared.availableOutputDevices()
        // A device that is gone falls back to the system default.
        if !outputDevices.contains(where: { $0.uid == appState.selectedAudioOutputDeviceUID }) {
            appState.selectedAudioOutputDeviceUID = ""
        }
    }

    // MARK: - Text

    /// Shows text set from outside, even while the text view has focus.
    private func showText(_ newValue: String) {
        guard editableText != newValue else { return }
        forceTextUpdate = true
        NSApp.keyWindow?.makeFirstResponder(nil)
        // Reset translation state when new text comes in
        if appState.translationState.isTranslated {
            appState.translationState = .idle
            appState.originalTextBeforeTranslation = ""
        }
        editableText = newValue
        // Reset force flag after a brief delay to allow SwiftUI to process the update
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            forceTextUpdate = false
        }
    }

    private func importTextFiles(_ providers: [NSItemProvider], at location: CGPoint) -> Bool {
        guard !isEditorDisabled,
              let editor = PanelTextViewHolder.shared.textView,
              editor.handlesTextFileDrop,
              let content = editor.window?.contentView else { return false }
        let point = NSPoint(x: location.x, y: content.isFlipped ? location.y : content.bounds.height - location.y)
        let index = editor.characterIndexForInsertion(at: editor.convert(point, from: content))
        guard !providers.isEmpty else { return false }
        Task { @MainActor [weak editor] in
            do {
                var urls = [URL]()
                for provider in providers {
                    let url: URL = try await withCheckedThrowingContinuation { continuation in
                        provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, error in
                            let url: URL?
                            if let data = item as? Data { url = URL(dataRepresentation: data, relativeTo: nil) }
                            else { url = item as? URL }
                            if let url { continuation.resume(returning: url) }
                            else { continuation.resume(throwing: error ?? TextFileImport.ImportError.unsupported) }
                        }
                    }
                    urls.append(url)
                }
                guard let editor, editor.window != nil else { return }
                try editor.insertTextFiles(urls, at: index)
            } catch {
                guard let window = editor?.window else { return }
                let alert = NSAlert()
                alert.messageText = NSLocalizedString("Could Not Import Text", comment: "Text file import error")
                alert.informativeText = error.localizedDescription
                await alert.beginSheetModal(for: window)
            }
        }
        return true
    }
}

/// The voice of the current provider.
struct TTSVoiceMenu: View {
    @Bindable var appState: AppState
    @State private var availableVoices: [TTSVoice] = []

    /// The voice's name without the description some providers append after a hyphen.
    private var currentName: String {
        // The list may still be the last provider's, or not loaded yet. The toolbar keeps the width
        // of what it shows first, so the name is looked up instead of showing the voice's ID.
        let isCurrent = { (voice: TTSVoice) in voice.id == appState.selectedTTSVoice }
        guard let voice = availableVoices.first(where: isCurrent)
                ?? TTSFactory.makeService(for: appState.selectedTTSProvider).availableVoices().first(where: isCurrent) else {
            return appState.selectedTTSVoice.isEmpty ? NSLocalizedString("Auto", comment: "Voice") : appState.selectedTTSVoice
        }
        return voice.name.components(separatedBy: " - ").first ?? voice.name
    }

    var body: some View {
        PanelValueMenu(name: NSLocalizedString("Voice", comment: "Panel setting"), symbol: "person.wave.2", value: currentName) {
            PanelChoices(name: NSLocalizedString("Voice", comment: "Panel setting"),
                         selection: $appState.selectedTTSVoice,
                         choices: availableVoices.map { ($0.id, $0.name) })
        }
        .onAppear {
            loadVoices()
        }
        .onChange(of: appState.selectedTTSProvider) { _, _ in
            loadVoices()
        }
        // Voices fetched after the panel opened (e.g. once a 1Password
        // reference is read) replace the built-in list shown so far.
        .onReceive(NotificationCenter.default.publisher(for: TTSVoiceCache.didUpdateNotification)) { notification in
            if notification.object as? TTSProvider == appState.selectedTTSProvider { loadVoices() }
        }
        // A 1Password reference read later (Settings, Reload, first use) makes
        // the key readable, which the launch refresh could not use.
        .onChange(of: APIKeyChangeSignal.shared.revision) { _, _ in
            fetchVoicesIfNeeded()
        }
    }

    /// Fetches voices if a key is already readable (no approval is asked);
    /// the cache update notification then reloads this list.
    private func fetchVoicesIfNeeded() {
        guard appState.selectedTTSProvider == .elevenLabs,
              TTSVoiceCache.shared.isCacheExpired(for: .elevenLabs) else { return }
        Task { await ElevenLabsTTS.fetchAndCacheVoices() }
    }

    private func loadVoices() {
        let service = TTSFactory.makeService(for: appState.selectedTTSProvider)
        availableVoices = service.availableVoices()
        fetchVoicesIfNeeded()

        // If current voice is not in the list, select the default or first voice
        if !availableVoices.contains(where: { $0.id == appState.selectedTTSVoice }) {
            if let defaultVoice = availableVoices.first(where: { $0.isDefault }) {
                appState.selectedTTSVoice = defaultVoice.id
            } else if let firstVoice = availableVoices.first {
                appState.selectedTTSVoice = firstVoice.id
            }
        }
    }
}

/// Speech speed; a value set elsewhere that is not a step here is listed too.
struct TTSSpeedMenu: View {
    @Bindable var appState: AppState
    static let steps: [Double] = [0.5, 0.75, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0]

    static func title(_ speed: Double) -> String {
        speed.formatted(.number.precision(.fractionLength(1...2))) + "×"
    }

    private var speeds: [Double] {
        Self.steps.contains(speed) ? Self.steps : (Self.steps + [speed]).sorted()
    }

    /// Without the rounding error of the slider in Settings.
    private var speed: Double { (appState.selectedTTSSpeed * 100).rounded() / 100 }

    var body: some View {
        PanelValueMenu(name: NSLocalizedString("Speed", comment: "Panel setting"), symbol: "gauge.with.needle", value: Self.title(appState.selectedTTSSpeed)) {
            PanelChoices(name: NSLocalizedString("Speed", comment: "Panel setting"),
                         selection: Binding(get: { speed }, set: setSpeed),
                         choices: speeds.map { ($0, Self.title($0)) })
        }
    }

    private func setSpeed(_ speed: Double) {
        appState.selectedTTSSpeed = speed
    }
}
