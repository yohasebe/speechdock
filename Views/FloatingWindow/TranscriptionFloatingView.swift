import SwiftUI

struct TranscriptionFloatingView: View {
    @Bindable var appState: AppState
    let onConfirm: (String) -> Void
    let onCancel: () -> Void
    var permissions = PermissionService.shared

    @State private var editedText: String = ""
    @State private var forceTextUpdate: Bool = false  // Force text view update (for external text changes)
    @State private var baseText: String = ""  // Text to preserve when resuming recording
    /// How many spaces the text lost at its start when it became the base of a recording.
    @State private var baseLead = 0
    @State private var isPreviewShown = false
    @State private var showCopiedFeedback: Bool = false
    @State private var isDragOver: Bool = false  // Track drag over state for file drop
    @ObservedObject private var shortcuts = ShortcutSettingsManager.shared

    /// A recording of this panel. The floating mic's recording is not: the panel is closed then,
    /// and its text must not be joined to what the mic hears.
    /// The panel's text with the replacement rules applied to what the recording has heard.
    /// Text from before the recording already has them, and is left as it is.
    private var textWithRulesApplied: String {
        guard isRecording else { return editedText }
        return baseText.followed(by: TextReplacementService.shared.applyReplacements(to: appState.currentSessionTranscription))
    }

    private var isRecording: Bool {
        (appState.transcriptionState == .recording || appState.transcriptionState == .preparing)
            && !appState.startedByFloatingMic
    }

    private var isTranscribingFile: Bool {
        appState.transcriptionState == .transcribingFile
    }

    /// Whether any transcription activity is happening (recording or file transcription)
    private var isBusy: Bool {
        isRecording || isTranscribingFile
    }

    /// Pasting is offered only to users who allowed it; the others copy the text.
    private var offersPaste: Bool { permissions.accessibilityGranted }

    private var isEditable: Bool {
        !isBusy && !appState.translationState.isTranslating && !appState.translationState.isTranslated
    }

    /// The original text while a translation is shown, so translating again starts from it.
    private var textToTranslate: String {
        appState.translationState.isTranslated && !appState.originalTextBeforeTranslation.isEmpty
            ? appState.originalTextBeforeTranslation : editedText
    }

    private var prompt: PanelPrompt? {
        if editedText.isEmpty, appState.invitesSpeech { return PanelPrompt(title: "Speak now", symbol: "mic.fill") }
        guard editedText.isEmpty, !isBusy, appState.transcriptionState != .processing else { return nil }
        return PanelPrompt(title: "Turn speech into text",
                           keys: shortcuts.shortcut(for: .sttRecord).displayString,
                           action: "starts recording",
                           note: appState.selectedRealtimeProvider.supportsFileTranscription ? "You can also drop an audio file here." : nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            PanelTextArea(text: editedText, prompt: prompt) { notice } editor: {
                ScrollableTextView(
                    text: Binding(get: { editedText }, set: { value in
                        editedText = value
                        if !isBusy && !appState.translationState.isTranslated { appState.editTranscription(value) }
                    }),
                    isEditable: isEditable,
                    appliedReplacements: Binding(
                        // A translation has none of the original's replacements
                        get: { appState.translationState.isTranslated ? [] : appState.panelReplacements },
                        set: { if !appState.translationState.isTranslated { appState.panelReplacements = $0 } }),
                    fontSize: CGFloat(appState.panelTextFontSize),
                    autoScrollToBottom: isRecording,  // Auto-scroll while recording
                    forceTextUpdate: forceTextUpdate,
                    handlesAudioFileDrop: true  // Handle audio file drops for transcription
                )
            }
            .overlay {
                if isDragOver && !isBusy {
                    RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.accent, lineWidth: 3).padding(.horizontal, 10)
                }
            }
            .onDrop(of: [.audio, .fileURL], isTargeted: $isDragOver) { providers in
                handleAudioFileDrop(providers)
            }
            footer
        }
        .frame(minWidth: 600, maxWidth: .infinity, minHeight: 220, maxHeight: .infinity)
        .background(Palette.window)
        .background {
            PanelHiddenShortcuts(appState: appState)
            Group {
                Button("", action: onCancel)
                    .applyCustomShortcut(shortcuts.shortcut(for: .sttCancel))
                Button("", action: saveTextToFile)
                    .applyCustomShortcut(shortcuts.shortcut(for: .sttSave))
                    .disabled(editedText.isEmpty || isBusy)
                Button("", action: showPreview)
                    .applyCustomShortcut(shortcuts.shortcut(for: .sttTargetSelect))
                    .disabled(!offersPaste)
            }
            .opacity(0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .toolbar { toolbar }
        .onChange(of: appState.panelStaysInFront, initial: true) { _, value in WindowLevelCoordinator.shared.panelStaysInFront = value }
        .onChange(of: appState.currentSessionTranscription) { _, newValue in
            // Update editedText during recording (append mode). It is emptied when a recording starts,
            // which says nothing about the text in the panel.
            if isRecording, !newValue.isEmpty {
                // Force update to ensure text appears even if text view has focus
                forceTextUpdate = true
                // Append new transcription to base text
                editedText = baseText.followed(by: newValue)
                // Reset force flag after a brief delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    forceTextUpdate = false
                }
            }
        }
        .onChange(of: appState.transcriptionState) { oldState, newState in
            // Handle result state (file transcription, history load, etc.)
            if case .result(let text) = newState {
                // Skip when transitioning from recording — the onChange(of: isRecording)
                // handler manages text state with baseText appending
                if case .recording = oldState { return }
                if case .preparing = oldState { return }
                forceTextUpdate = true
                NSApp.keyWindow?.makeFirstResponder(nil)
                editedText = text
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    forceTextUpdate = false
                }
            }
        }
        .onChange(of: appState.translationState) { oldState, newState in
            // Handle translation state changes
            switch newState {
            case .translated(let translatedText):
                // Force update and resign first responder to allow text update
                forceTextUpdate = true
                NSApp.keyWindow?.makeFirstResponder(nil)
                editedText = translatedText
                dprint("TranscriptionFloatingView: Translation complete, editedText updated to length \(translatedText.count)")

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    forceTextUpdate = false
                }
            case .idle:
                // When reverting to original, restore original text
                if oldState.isTranslated && !appState.originalTextBeforeTranslation.isEmpty {
                    forceTextUpdate = true
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    editedText = appState.originalTextBeforeTranslation
                    dprint("TranscriptionFloatingView: Reverted to original text")

                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        forceTextUpdate = false
                    }
                }
            case .error(let message):
                dprint("TranscriptionFloatingView: Translation error: \(message)")

            case .translating:
                break
            }
        }
        .onChange(of: isRecording) { _, newValue in
            if newValue {
                // Recording started
                // Note: Don't sync editedText to currentTranscription here - it causes duplication
                // when onChange(currentTranscription) fires with baseText still holding old value.
                // Subtitle uses currentSessionTranscription (reset in startRecording), not currentTranscription.
                // Save current text as base for append mode
                baseText = editedText.trimmingCharacters(in: .whitespaces)
                baseLead = baseText.isEmpty ? 0 : (editedText as NSString).range(of: baseText).location
            } else {
                // Recording stopped: the rules apply to what it heard, and the panel shows the result
                let replaced = TextReplacementService.shared.replacing(in: appState.currentSessionTranscription)
                if !replaced.text.isEmpty || !appState.currentSessionTranscription.isEmpty {
                    let text = baseText.followed(by: replaced.text)
                    let baseLength = (baseText as NSString).length
                    // The text from before lost the spaces at its start when the recording was added to it
                    appState.panelReplacements = appState.panelReplacements
                        .map { $0.moved(by: -baseLead) }
                        .filter { $0.range.location >= 0 && NSMaxRange($0.range) <= baseLength }
                        + replaced.marks.moved(from: replaced.text, intoEndOf: text).filter { $0.range.location >= baseLength }
                    if text != editedText {
                        forceTextUpdate = true
                        editedText = text
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { forceTextUpdate = false }
                    }
                }
                baseText = editedText.trimmingCharacters(in: .whitespaces)
                appState.currentTranscription = editedText
            }
        }
        .onChange(of: textToTranslate, initial: true) { _, newValue in appState.transcriptionPanelText = newValue }
        .onAppear {
            editedText = appState.currentTranscription
            baseText = editedText.trimmingCharacters(in: .whitespaces)
            permissions.refreshAllPermissions()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // The user may come back from System Settings
            permissions.refreshAllPermissions()
        }
        .onReceive(NotificationCenter.default.publisher(for: .audioFileDropped)) { notification in
            // Handle audio file dropped from FocusableTextView
            guard appState.showFloatingWindow, !isBusy else { return }
            if let url = notification.object as? URL {
                appState.transcribeAudioFile(url)
            }
        }
    }

    // MARK: - Parts

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            PanelValueMenu(name: NSLocalizedString("Language", comment: "Panel setting"), symbol: "globe", value: languageName) {
                PanelChoices(name: NSLocalizedString("Language", comment: "Panel setting"),
                             selection: $appState.selectedSTTLanguage,
                             choices: LanguageCode.choices(for: appState.selectedRealtimeProvider).map { ($0.rawValue, $0.displayName) })
            }
            .disabled(isBusy)
            PanelValueMenu(name: NSLocalizedString("Provider", comment: "Panel setting"), symbol: "cpu", value: appState.selectedRealtimeProvider.rawValue) {
                PanelChoices(name: NSLocalizedString("Provider", comment: "Panel setting"),
                             selection: $appState.selectedRealtimeProvider,
                             choices: RealtimeSTTProvider.allCases
                                .filter { appState.apiKeyManager.canUse(keyName: $0.envKeyName) }
                                .map { ($0, $0.rawValue) })
            }
            .disabled(isBusy)
            AudioInputMenu(appState: appState)
                .disabled(isBusy)
        }
        ToolbarItem(placement: .primaryAction) {
            Menu {
                Toggle("Subtitles", isOn: Binding(get: { appState.areSubtitlesShown }, set: { _ in appState.toggleSubtitleMode() }))
                    .disabled(isTranscribingFile)
                if offersPaste {
                    Button("Select Target", action: showPreview)
                } else {
                    Button("Allow Pasting into Other Apps...") { WindowManager.shared.openSettingsWindow(selectedCategory: .general) }
                }
                Divider()
                Button("Save Text...", action: saveTextToFile)
                    .disabled(editedText.isEmpty || isBusy)
                PanelTextMenuItems(appState: appState, hasText: !editedText.isEmpty, canEdit: isEditable) {
                    editedText = ""
                    baseText = ""
                    appState.panelReplacements = []
                    appState.clearTranscription()
                }
            } label: {
                Label("More", systemImage: "ellipsis")
            }
            .menuIndicator(.hidden)
        }
    }

    private var languageName: String {
        (LanguageCode(rawValue: appState.selectedSTTLanguage) ?? .auto).displayName
    }

    @ViewBuilder
    private var notice: some View {
        switch appState.transcriptionState {
        case .preparing, .recording:
            if appState.invitesSpeech {
                // An empty panel says it in the middle
                if !editedText.isEmpty { PanelNotice(kind: .ready, text: NSLocalizedString("Speak now", comment: "Recording status")) }
            } else if !appState.isHearing, appState.transcriptionState == .preparing || appState.selectedAudioInputSourceType == .microphone {
                PanelNotice(kind: .progress, text: appState.recordingPreparationMessage ?? NSLocalizedString("Preparing the microphone...", comment: "Recording status"))
            }
        case .transcribingFile:
            PanelNotice(kind: .progress, text: NSLocalizedString("Transcribing file...", comment: "Panel status")) {
                appState.cancelFileTranscription()
            }
        case .processing:
            PanelNotice(kind: .progress, text: NSLocalizedString("Transcribing...", comment: "Panel status"))
        case .error(let message):
            PanelNotice(kind: .error, text: message, onClose: { appState.transcriptionState = .idle })
        case .idle, .result:
            if case .error(let message) = appState.translationState {
                PanelNotice(kind: .error, text: message, onClose: { appState.translationState = .idle })
            }
        }
    }

    static func duration(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(seconds)).formatted(.time(pattern: seconds < 3600 ? .minuteSecond : .hourMinuteSecond))
    }

    private var footer: some View {
        PanelFooter {
            if appState.isHearing || appState.transcriptionState == .recording {
                recordingStatus
            } else {
                // Stays in place while busy, so the row does not move.
                TranslationControls(appState: appState, text: textToTranslate).disabled(isBusy)
            }
        } main: {
            recordButton
        } trailing: {
            copyButton
            if offersPaste {
                ZStack { pasteButton }
                    .popover(isPresented: $isPreviewShown) {
                        PasteDestinationPicker(manager: appState.floatingWindowManager, isPresented: $isPreviewShown)
                            .frame(width: 520, height: 320)
                    }
            }
        }
    }

    private var recordingStatus: some View {
        HStack(spacing: 11) {
            RecordingWaveform()
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: Self.duration(appState.recordingDuration))
                    .font(.system(size: 15, weight: .medium))
                    .monospacedDigit()
                Text(verbatim: AudioInputMenu.sourceName(appState))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var copyButton: some View {
        PanelButton(isMain: !offersPaste && !editedText.isEmpty && !isBusy) { copyTextToClipboard() } label: {
            // Both titles are laid out, so the row does not move when they swap.
            ZStack {
                Label("Copy", systemImage: "doc.on.doc").opacity(showCopiedFeedback ? 0 : 1)
                Label("Copied", systemImage: "checkmark").opacity(showCopiedFeedback ? 1 : 0)
            }
        }
        .keyboardShortcut("c", modifiers: [.command, .shift])
        .help("⇧⌘C")
        .disabled(editedText.isEmpty || isTranscribingFile)
    }

    @ViewBuilder
    private var recordButton: some View {
        if appState.transcriptionState == .preparing && !appState.isHearing {
            RoundButton(title: "Cancel", symbol: "xmark", color: .secondary) { appState.stopRecording() }
                .keyboardShortcut(.escape, modifiers: [])
        } else if isRecording || appState.isHearing {
            RoundButton(title: "Stop Recording", symbol: "stop.fill", color: Palette.recording, isActive: true) { appState.toggleRecording() }
                .applyCustomShortcut(shortcuts.shortcut(for: .sttStop))
                .help(Self.help("Stop Recording", shortcuts.shortcut(for: .sttStop)))
        } else {
            RoundButton(title: "Record", symbol: "mic.fill", color: Palette.recording, action: startRecordingWithAppend)
                .applyCustomShortcut(shortcuts.shortcut(for: .sttRecord))
                .help(Self.help(editedText.isEmpty ? "Record" : "Record More", shortcuts.shortcut(for: .sttRecord)))
                .disabled(isTranscribingFile || appState.transcriptionState == .processing)
        }
    }

    static func help(_ key: String, _ shortcut: CustomShortcut) -> String {
        "\(NSLocalizedString(key, comment: "Panel action")) (\(shortcut.displayString))"
    }

    @ViewBuilder
    private var pasteButton: some View {
        if isRecording {
            let shortcut = shortcuts.shortcut(for: .sttPaste)
            PanelButton {
                // Rules that leave nothing of the text leave nothing to paste
                let text = textWithRulesApplied
                if text.isEmpty { appState.stopRecording() } else { appState.stopRecordingAndInsert(text) }
            } label: {
                HStack(spacing: 6) {
                    if let icon = appState.floatingWindowManager.selectedWindow?.appIcon {
                        Image(nsImage: icon).resizable().frame(width: 17, height: 17)
                    }
                    Text("Stop and Paste")
                }
            }
            .applyCustomShortcut(shortcut)
            .help(shortcut.displayString)
            .disabled(appState.transcriptionState == .preparing || editedText.isEmpty)
        } else {
            PasteControl(manager: appState.floatingWindowManager, shortcut: shortcuts.shortcut(for: .sttPaste),
                         isMain: !editedText.isEmpty, canPaste: !editedText.isEmpty && !isTranscribingFile,
                         onPreview: showPreview) { onConfirm(editedText) }
        }
    }

    private func showPreview() {
        appState.floatingWindowManager.refreshAvailableWindows()
        isPreviewShown.toggle()
    }

    private func startRecordingWithAppend() {
        // Save current text BEFORE starting recording
        baseText = textToTranslate.trimmingCharacters(in: .whitespaces)
        appState.toggleRecording()
    }

    /// Handle audio file drop
    private func handleAudioFileDrop(_ providers: [NSItemProvider]) -> Bool {
        // Don't accept drops while recording or transcribing
        guard !isBusy else { return false }
        let panelID = appState.transcriptionPanelID

        for provider in providers {
            // Try to load as file URL
            if provider.hasItemConformingToTypeIdentifier("public.file-url") {
                provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, error in
                    if let error = error {
                        dprint("Drop error: \(error)")

                        return
                    }

                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else {
                        return
                    }

                    // Check the format against the current provider and start
                    // transcription on the main thread
                    Task { @MainActor in
                        guard appState.showFloatingWindow, appState.transcriptionPanelID == panelID else { return }
                        let sttProvider = appState.selectedRealtimeProvider
                        guard AudioFileSupport.accepts(url, for: sttProvider) else {
                            let formats = AudioFileSupport.formatHint(for: sttProvider)
                            showDropNotice(String(format: NSLocalizedString("Unsupported file format: .%@\n\nSupported formats: %@", comment: "File transcription error"), url.pathExtension.lowercased(), formats))
                            return
                        }
                        appState.transcribeAudioFile(url)
                    }
                }
                return true
            }
        }
        return false
    }

    /// Show notification alert for drop issues
    private func showDropNotice(_ message: String) {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("File Transcription", comment: "File transcription alert title")
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))

        // Presented as a sheet on the active window.

        WindowPresentation.alert(alert)
    }

    /// Copy all text to clipboard
    private func copyTextToClipboard() {
        guard !editedText.isEmpty else { return }
        let text = textWithRulesApplied
        guard !text.isEmpty, ClipboardService.shared.copyToClipboard(text) else { return }

        // Show "Copied!" feedback
        withAnimation(.easeInOut(duration: 0.2)) {
            showCopiedFeedback = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            withAnimation(.easeInOut(duration: 0.2)) {
                showCopiedFeedback = false
            }
        }
    }

    /// Save transcribed text to a file using NSSavePanel
    private func saveTextToFile() {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.plainText]
        savePanel.nameFieldStringValue = "transcription.txt"
        savePanel.title = NSLocalizedString("Save Transcription", comment: "Save panel title")
        savePanel.message = NSLocalizedString("Choose a location to save the transcribed text", comment: "Save panel message")
        WindowLevelCoordinator.configureSavePanel(savePanel)

        // Activate app and bring panel to front
        NSApp.activate(ignoringOtherApps: true)

        WindowPresentation.panel(savePanel) { response in
            if response == .OK, let url = savePanel.url {
                do {
                    try editedText.write(to: url, atomically: true, encoding: .utf8)
                } catch {
                    dprint("Failed to save transcription: \(error)")

                    let alert = NSAlert()
                    alert.messageText = NSLocalizedString("Save Failed", comment: "Alert title when saving transcription fails")
                    alert.informativeText = error.localizedDescription
                    alert.alertStyle = .warning
                    alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))

                    // Presented as a sheet on the active window.

                    WindowPresentation.alert(alert)
                }
            }
        }
    }
}

/// Pastes into the window it names; the arrow beside it chooses another.
struct PasteControl: View {
    @ObservedObject var manager: FloatingWindowManager
    let shortcut: CustomShortcut
    let isMain: Bool
    let canPaste: Bool
    let onPreview: () -> Void
    let onPaste: () -> Void

    private var title: String {
        guard let window = manager.selectedWindow else { return NSLocalizedString("Paste", comment: "Panel action") }
        return String(format: NSLocalizedString("Paste into %@", comment: "Panel action: app name"), window.ownerName)
    }

    var body: some View {
        PanelSplitButton(isMain: isMain, menuName: "Paste Destination", canAct: canPaste, shortcut: shortcut, action: onPaste) {
            HStack(spacing: 6) {
                if let icon = manager.selectedWindow?.appIcon {
                    Image(nsImage: icon).resizable().frame(width: 17, height: 17)
                } else {
                    Image(systemName: "doc.on.clipboard")
                }
                Text(verbatim: title).truncationMode(.middle).frame(maxWidth: 170).fixedSize(horizontal: true, vertical: false)
            }
        } items: {
            Picker("Paste Destination", selection: Binding(get: { manager.selectedWindow?.id }, set: select)) {
                ForEach(manager.availableWindows) { window in
                    Text(verbatim: Self.name(of: window)).tag(Optional(window.id))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            Divider()
            Button("Choose with Preview...", action: onPreview)
            Button("Update List") { manager.refreshAvailableWindows() }
        }
    }

    private func select(_ id: CGWindowID?) {
        if let window = manager.availableWindows.first(where: { $0.id == id }) { manager.selectWindow(window) }
    }

    private static func name(of window: WindowInfo) -> String {
        window.windowTitle.isEmpty || window.windowTitle == window.ownerName
            ? window.ownerName : "\(window.ownerName): \(window.windowTitle)"
    }
}

/// Where the sound comes from: a microphone, the Mac, or one app.
struct AudioInputMenu: View {
    @Bindable var appState: AppState
    @ObservedObject private var capture = SystemAudioCaptureService.shared

    static func symbol(_ source: AudioInputSourceType) -> String {
        switch source {
        case .microphone: return "mic"
        case .systemAudio: return "speaker.wave.2"
        case .applicationAudio: return "app"
        }
    }

    /// The microphone or app that is, or would be, recorded.
    static func sourceName(_ appState: AppState) -> String {
        switch appState.selectedAudioInputSourceType {
        case .microphone:
            let uid = appState.selectedAudioInputDeviceUID
            let inputs = appState.audioInputManager
            let device = uid.isEmpty ? inputs.defaultInputDevice() : inputs.availableInputDevices().first { $0.uid == uid }
            return device?.name ?? NSLocalizedString("Microphone", comment: "Audio input source")
        case .systemAudio:
            return NSLocalizedString("System Audio", comment: "Audio input source")
        case .applicationAudio:
            return appState.systemAudioCaptureService.availableApps.first { $0.bundleID == appState.selectedAudioAppBundleID }?.name
                ?? NSLocalizedString("App Audio", comment: "Audio input source")
        }
    }

    var body: some View {
        PanelValueMenu(name: NSLocalizedString("Audio Input", comment: "Panel setting"), symbol: Self.symbol(appState.selectedAudioInputSourceType), value: Self.sourceName(appState)) {
            Section("Microphone") {
                ForEach(appState.audioInputManager.availableInputDevices()) { device in
                    choice(device.name, isOn: appState.selectedAudioInputSourceType == .microphone && appState.selectedAudioInputDeviceUID == device.uid) {
                        appState.selectedAudioInputSourceType = .microphone
                        appState.selectedAudioInputDeviceUID = device.uid
                    }
                }
            }
            Section("Sound of This Mac") {
                choice(NSLocalizedString("System Audio", comment: "Audio input source"), isOn: appState.selectedAudioInputSourceType == .systemAudio) {
                    guard PermissionService.shared.ensureAccess(for: .systemAudioRecording) else { return }
                    appState.selectedAudioInputSourceType = .systemAudio
                }
                if appState.hasScreenRecordingPermission {
                    Menu("App Audio") {
                        let recent = capture.availableApps.filter(\.isRecentlyUsed)
                        if !recent.isEmpty {
                            Section("Recent") { ForEach(recent) { appChoice($0) } }
                        }
                        ForEach(capture.availableApps.filter { !$0.isRecentlyUsed }) { appChoice($0) }
                        Divider()
                        Button("Refresh Apps") { refreshApps() }
                    }
                } else {
                    Button("App Audio") { PermissionService.shared.ensureAccess(for: .systemAudioRecording) }
                }
            }
        }
        .onAppear {
            // A microphone that is gone falls back to the system default.
            let devices = appState.audioInputManager.availableInputDevices()
            if appState.selectedAudioInputSourceType == .microphone, !devices.contains(where: { $0.uid == appState.selectedAudioInputDeviceUID }) {
                appState.selectedAudioInputDeviceUID = ""
            }
            refreshApps()
        }
    }

    private func choice(_ title: String, isOn: Bool, select: @escaping () -> Void) -> some View {
        Toggle(title, isOn: Binding(get: { isOn }, set: { _ in select() }))
    }

    private func appChoice(_ app: CapturableApplication) -> some View {
        choice(app.name, isOn: appState.selectedAudioInputSourceType == .applicationAudio && appState.selectedAudioAppBundleID == app.bundleID) {
            appState.selectedAudioInputSourceType = .applicationAudio
            appState.selectedAudioAppBundleID = app.bundleID
            capture.recordAppUsage(bundleID: app.bundleID)
            refreshApps()
        }
    }

    private func refreshApps() {
        Task { await capture.refreshAvailableApps() }
    }
}

/// The windows text can be pasted into, with a picture of the highlighted one.
struct PasteDestinationPicker: View {
    @ObservedObject var manager: FloatingWindowManager
    @Binding var isPresented: Bool
    @State private var highlighted: CGWindowID?
    @FocusState private var isListFocused: Bool

    private var window: WindowInfo? {
        manager.availableWindows.first { $0.id == highlighted }
    }

    var body: some View {
        HStack(spacing: 0) {
            List(manager.availableWindows, selection: $highlighted) { window in
                HStack(spacing: 8) {
                    if let icon = window.appIcon {
                        Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(verbatim: window.ownerName)
                        if !window.windowTitle.isEmpty {
                            Text(verbatim: window.windowTitle).font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                }
            }
            .focused($isListFocused)
            .onKeyPress(.return) { choose() }
            .frame(width: 240)
            Divider()
            VStack(spacing: 12) {
                Group {
                    if let thumbnail = window?.thumbnail {
                        Image(nsImage: thumbnail).resizable().aspectRatio(contentMode: .fit)
                    } else {
                        Text("No Preview").foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Button("Use This Window") { _ = choose() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(window == nil)
            }
            .padding(14)
        }
        .onAppear {
            highlighted = manager.selectedWindow?.id ?? manager.availableWindows.first?.id
            isListFocused = true
        }
        .onChange(of: highlighted) { _, id in
            if let id { manager.loadThumbnailIfNeeded(for: id) }
        }
    }

    private func choose() -> KeyPress.Result {
        guard let window else { return .ignored }
        manager.selectWindow(window)
        isPresented = false
        return .handled
    }
}
