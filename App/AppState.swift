import SwiftUI
import Combine
import AVFoundation
import ApplicationServices

#if compiler(>=6.1)
import Translation
#endif

enum TranscriptionState: Equatable {
    case idle
    case preparing  // Starting up audio capture and connection
    case recording
    case transcribingFile  // Transcribing an audio file
    case processing
    case result(String)
    case error(String)
}

/// When the transcription and speech panels stay in front of other apps.
enum PanelStyle: String, CaseIterable {
    case whileInUse
    case always
    case never

    var displayName: String {
        switch self {
        case .whileInUse: return NSLocalizedString("While in Use", comment: "When panels stay in front")
        case .always: return NSLocalizedString("Always", comment: "When panels stay in front")
        case .never: return NSLocalizedString("Never", comment: "When panels stay in front")
        }
    }
}

@MainActor
@Observable
final class AppState {
    /// The unit-test host gets a state that neither reads nor saves preferences,
    /// so a test run cannot change the settings of a development copy.
    static let shared = AppState(startServices: !RuntimeContext.isUnitTestHost)

    // MARK: - App Initialization
    /// Flag indicating whether the app has completed initialization
    /// AppleScript commands should wait for this before executing
    var isInitialized = false

    // MARK: - Donation Reminder
    var firstLaunchDate: Date? {
        didSet {
            guard !isLoadingPreferences else { return }
            UserDefaults.standard.set(firstLaunchDate, forKey: "firstLaunchDate")
        }
    }
    var donationReminderCount: Int = 0 {
        didSet {
            guard !isLoadingPreferences else { return }
            UserDefaults.standard.set(donationReminderCount, forKey: "donationReminderCount")
        }
    }
    var donationDismissedPermanently: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            UserDefaults.standard.set(donationDismissedPermanently, forKey: "donationDismissedPermanently")
        }
    }
    var nextDonationReminderDate: Date? {
        didSet {
            guard !isLoadingPreferences else { return }
            UserDefaults.standard.set(nextDonationReminderDate, forKey: "nextDonationReminderDate")
        }
    }

    // MARK: - STT State
    var isRecording = false
    var currentTranscription = ""
    var transcriptionState: TranscriptionState = .idle {
        didSet { if hasServiceToLeave { leaveServicesWithoutKey() } }
    }
    /// A key was removed while its service was in use.
    @ObservationIgnored private var hasServiceToLeave = false
    /// Current session's transcription text (from STT service, for subtitle display only)
    private var currentSessionTranscription: String = ""
    /// Text to display in subtitle (only text from current recording session)
    var subtitleText: String {
        return currentSessionTranscription
    }
    var recordingDuration: TimeInterval = 0  // Cumulative recording duration
    var recordingStartTime: Date?  // Internal for FloatingMicButtonManager access
    var durationTimer: Timer?  // Internal for FloatingMicButtonManager access

    // Realtime STT provider and model selection
    var selectedRealtimeProvider: RealtimeSTTProvider = .macOS {
        didSet {
            guard !isLoadingPreferences else { return }
            // Reset model to default for new provider
            let service = RealtimeSTTFactory.makeService(for: selectedRealtimeProvider)
            if let defaultModel = service.availableModels().first(where: { $0.isDefault }) {
                selectedRealtimeSTTModel = defaultModel.id
            } else if let firstModel = service.availableModels().first {
                selectedRealtimeSTTModel = firstModel.id
            } else {
                selectedRealtimeSTTModel = ""
            }
            // macOS provider doesn't support Auto — set default language if Auto is selected
            if selectedRealtimeProvider == .macOS && selectedSTTLanguage.isEmpty {
                selectedSTTLanguage = LanguageCode.defaultLanguage(for: .macOS).rawValue
            }
            savePreferences()
        }
    }
    var selectedRealtimeSTTModel: String = "" {  // Empty means use default
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    // MARK: - TTS State
    var ttsState: TTSState = .idle {
        didSet { if hasServiceToLeave { leaveServicesWithoutKey() } }
    }
    var ttsText = ""
    /// The text in the speech panel as the user sees it, before any translation.
    @ObservationIgnored var speechPanelText = ""
    /// Text of a speech panel that gave way to transcription, shown when it opens again.
    @ObservationIgnored private var keptSpeechTexts = KeptTexts()
    /// The text last put into the speech panel from outside, to tell it from edited text.
    @ObservationIgnored private var loadedSpeechText = ""
    /// Counts the texts put in from outside, so that the panel also shows one it has been edited from.
    private(set) var speechTextRevision = 0
    /// Waits for the text selected in another app.
    @ObservationIgnored private var selectionCopyTask: Task<Void, Never>?
    var selectedTTSProvider: TTSProvider = .macOS {
        didSet {
            guard !isLoadingPreferences else { return }
            // Reset voice and model to defaults for new provider
            let service = TTSFactory.makeService(for: selectedTTSProvider)

            // Set default voice
            if let defaultVoice = service.availableVoices().first(where: { $0.isDefault }) {
                selectedTTSVoice = defaultVoice.id
            } else if let firstVoice = service.availableVoices().first {
                selectedTTSVoice = firstVoice.id
            } else {
                selectedTTSVoice = ""
            }

            // Set default model
            if let defaultModel = service.availableModels().first(where: { $0.isDefault }) {
                selectedTTSModel = defaultModel.id
            } else if let firstModel = service.availableModels().first {
                selectedTTSModel = firstModel.id
            } else {
                selectedTTSModel = ""
            }

            // Clear audio cache when provider changes
            stopTTS()

            savePreferences()
        }
    }
    var selectedTTSVoice: String = "" {  // Empty means auto-detect
        didSet {
            guard !isLoadingPreferences else { return }
            endPausedSpeech()
            savePreferences()
        }
    }
    var selectedTTSModel: String = "" {  // Empty means use default
        didSet {
            guard !isLoadingPreferences else { return }
            endPausedSpeech()
            savePreferences()
        }
    }
    var selectedTTSSpeed: Double = 1.0 {  // Speed multiplier (1.0 = normal)
        didSet {
            guard !isLoadingPreferences else { return }
            // Also for audio still being made, which starts at the speed chosen by then
            ttsService?.selectedSpeed = selectedTTSSpeed
            ttsService?.setPlaybackRate(Float(selectedTTSSpeed))
            savePreferences()
        }
    }
    var showTTSWindow = false {
        didSet { if !showTTSWindow { keptSpeech = nil } }
    }
    /// Paused audio is of the text and voice as they were; once they change, the next play starts anew.
    private func endPausedSpeech() {
        if ttsState == .paused { stopTTS() }
    }
    private var ttsPlaybackTask: Task<Void, Never>?
    private var ttsGeneration = UUID()
    /// The last complete audio, played again when the same text is spoken with the same settings.
    private var keptSpeech: KeptSpeech?
    var speechReplayFactory: (KeptSpeech) -> TTSService = { SpeechReplay($0) }

    private func synthesisKey(for text: String) -> TTSAudioCacheKey {
        TTSAudioCacheKey(text: text, provider: selectedTTSProvider, model: selectedTTSModel,
            voice: selectedTTSVoice, speed: selectedTTSSpeed, language: selectedTTSLanguage,
            rules: TextReplacementService.shared.rules,
            builtInSettings: TextReplacementService.shared.builtInSettings)
    }
    var isSavingAudio = false  // Loading state for audio save

    // MARK: - Translation State
    var effectiveTranslationSelection: TranslationSelection {
        TranslationFactory.selection(for: translationTargetLanguage, preferredProvider: translationProvider,
                                     savedModel: selectedTranslationModel)
    }
    var effectiveTranslationProvider: TranslationProvider { effectiveTranslationSelection.provider }

    var translationState: TranslationState = .idle
    var translationProvider: TranslationProvider = .macOS {
        didSet {
            guard !isLoadingPreferences else { return }
            // Reset model if current selection is not available for the new provider
            let availableIds = translationProvider.availableModels.map { $0.id }
            if !availableIds.contains(selectedTranslationModel) {
                selectedTranslationModel = translationProvider.defaultModelId
            }
            // Clear subtitle translation cache and reset error state
            SubtitleTranslationService.shared.invalidate(appState: self)
            if case .error = subtitleTranslationState {
                subtitleTranslationState = .idle
            }
            savePreferences()
        }
    }
    var selectedTranslationModel: String = "system" {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }
    var translationTargetLanguage: LanguageCode = .japanese {
        didSet {
            guard !isLoadingPreferences else { return }
            // Clear subtitle translation cache and reset error state when language changes
            SubtitleTranslationService.shared.invalidate(appState: self)
            if case .error = subtitleTranslationState {
                subtitleTranslationState = .idle
            }
            // Disable subtitle translation if STT language matches translation target
            if subtitleTranslationEnabled && isSTTLanguageSameAsTranslationTarget {
                subtitleTranslationEnabled = false
            }
            savePreferences()
        }
    }

    /// Whether the STT language is the same as the translation target language.
    /// Returns false when STT language is Auto (unknown at config time).
    var isSTTLanguageSameAsTranslationTarget: Bool {
        guard !selectedSTTLanguage.isEmpty else { return false }  // Auto
        return selectedSTTLanguage == translationTargetLanguage.rawValue
    }
    /// Original text before translation (for reverting)
    var originalTextBeforeTranslation: String = ""
    /// Saved TTS language before translation (for restoring when reverting)
    var savedTTSLanguageBeforeTranslation: String?
    private var translationTask: Task<Void, Never>?
    private var translationService: TranslationServiceProtocol?

    /// Language availability cache for macOS Translation (0=unsupported, 1=needs download, 2=installed)
    var macOSTranslationLanguageCache: [LanguageCode: Int] = [:]
    var hasCachedMacOSTranslationLanguages = false
    private var isCheckingLanguageAvailability = false

    // MARK: - Language Settings
    var selectedSTTLanguage: String = "" {  // "" = Auto
        didSet {
            guard !isLoadingPreferences else { return }
            // Disable subtitle translation if STT language now matches translation target
            if subtitleTranslationEnabled && isSTTLanguageSameAsTranslationTarget {
                subtitleTranslationEnabled = false
            }
            savePreferences()
        }
    }
    var selectedTTSLanguage: String = "" {  // "" = Auto (used by ElevenLabs and Grok)
        didSet {
            guard !isLoadingPreferences else { return }
            endPausedSpeech()
            savePreferences()
        }
    }

    // MARK: - Audio Input Settings
    var selectedAudioInputDeviceUID: String = "" {  // "" = System Default
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    // MARK: - Audio Output Settings
    var selectedAudioOutputDeviceUID: String = "" {  // "" = System Default
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Audio input source type (microphone, system audio, or app audio)
    var selectedAudioInputSourceType: AudioInputSourceType = .microphone {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Bundle ID of the selected app for app-specific audio capture
    var selectedAudioAppBundleID: String = "" {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Current audio input source configuration
    var currentAudioInputSource: AudioInputSource {
        switch selectedAudioInputSourceType {
        case .microphone:
            return .microphone
        case .systemAudio:
            return .systemAudio
        case .applicationAudio:
            let appName = SystemAudioCaptureService.shared.availableApps
                .first { $0.bundleID == selectedAudioAppBundleID }?.name ?? "App"
            return .app(bundleID: selectedAudioAppBundleID, name: appName)
        }
    }

    let audioInputManager = AudioInputManager.shared
    let systemAudioCaptureService = SystemAudioCaptureService.shared

    // MARK: - VAD Auto-Stop Settings
    /// Minimum recording duration before VAD auto-stop becomes active (seconds)
    var vadMinimumRecordingTime: Double = 10.0 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Duration of silence required to trigger auto-stop (seconds)
    var vadSilenceDuration: Double = 3.0 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Whether to close STT panel after pasting text (default: false = keep panel open)
    var closePanelAfterPaste: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Font size for STT/TTS panel text areas (default: 13 = system font size)
    var panelTextFontSize: Double = 13.0 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Default font size for panel text areas
    static let defaultPanelTextFontSize: Double = 13.0
    /// Minimum font size for panel text areas
    static let minPanelTextFontSize: Double = 12.0
    /// Maximum font size for panel text areas
    static let maxPanelTextFontSize: Double = 24.0
    /// Font size step for increase/decrease
    static let panelTextFontSizeStep: Double = 1.0

    /// Increase panel text font size
    func increasePanelTextFontSize() {
        let newSize = min(panelTextFontSize + Self.panelTextFontSizeStep, Self.maxPanelTextFontSize)
        if newSize != panelTextFontSize {
            panelTextFontSize = newSize
        }
    }

    /// Decrease panel text font size
    func decreasePanelTextFontSize() {
        let newSize = max(panelTextFontSize - Self.panelTextFontSizeStep, Self.minPanelTextFontSize)
        if newSize != panelTextFontSize {
            panelTextFontSize = newSize
        }
    }

    /// Reset panel text font size to default
    func resetPanelTextFontSize() {
        if panelTextFontSize != Self.defaultPanelTextFontSize {
            panelTextFontSize = Self.defaultPanelTextFontSize
        }
    }

    // MARK: - Auto-Start Settings
    /// Whether to automatically start recording when STT panel opens (default: false = wait for user action)
    var sttAutoStart: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Whether to automatically start speaking when TTS panel opens with text (default: false = wait for user action)
    var ttsAutoSpeak: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// When the panels stay in front of other apps
    var panelStyle: PanelStyle = .whileInUse {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    // MARK: - Subtitle Mode Settings
    /// Whether subtitle mode is enabled
    var subtitleModeEnabled: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            if !subtitleModeEnabled && oldValue {
                // Clean up translation service when subtitle mode is disabled
                SubtitleTranslationService.shared.reset()
            }
            updateSubtitleOverlay()
            savePreferences()
        }
    }

    /// Subtitle overlay position (top or bottom)
    var subtitlePosition: SubtitlePosition = .bottom {
        didSet {
            guard !isLoadingPreferences else { return }
            // Clear custom position when user explicitly changes position setting
            if subtitleUseCustomPosition {
                subtitleUseCustomPosition = false
            } else {
                SubtitleOverlayManager.shared.updatePosition()
            }
            savePreferences()
        }
    }

    /// Subtitle font size (18-48pt)
    var subtitleFontSize: Double = 28.0 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Subtitle text opacity (0.0-1.0)
    var subtitleOpacity: Double = 0.85 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Subtitle background opacity (0.0-1.0)
    var subtitleBackgroundOpacity: Double = 0.5 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Maximum number of lines to display (2-8)
    var subtitleMaxLines: Int = 3 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Whether to hide STT panel when subtitle mode is active
    var subtitleHidePanelWhenActive: Bool = true {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Whether to use custom position instead of preset top/bottom
    var subtitleUseCustomPosition: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            // Only update position if not during drag and not being set by manager
            if !SubtitleOverlayManager.shared.isDragging {
                SubtitleOverlayManager.shared.updatePosition()
            }
            savePreferences()
        }
    }

    /// Set custom position flag without triggering updatePosition
    /// Used by SubtitleOverlayManager during drag operations
    func setCustomPositionFlag(_ value: Bool) {
        guard subtitleUseCustomPosition != value else { return }
        // Temporarily prevent the didSet from calling updatePosition
        let wasLoading = isLoadingPreferences
        isLoadingPreferences = true
        subtitleUseCustomPosition = value
        isLoadingPreferences = wasLoading
        savePreferences()
    }

    /// Custom X position for subtitle overlay
    var subtitleCustomX: Double = 0 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    /// Custom Y position for subtitle overlay
    var subtitleCustomY: Double = 0 {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    // MARK: - Subtitle Translation Settings

    /// Whether real-time translation is enabled for subtitles
    var subtitleTranslationEnabled: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            // Prevent enabling when STT language matches translation target
            if subtitleTranslationEnabled && isSTTLanguageSameAsTranslationTarget {
                subtitleTranslationEnabled = false
                return
            }
            SubtitleTranslationService.shared.invalidate(appState: self)
            savePreferences()
        }
    }

    /// Whether to show original text along with translation
    var subtitleShowOriginal: Bool = false {
        didSet {
            guard !isLoadingPreferences else { return }
            savePreferences()
        }
    }

    // MARK: - Subtitle Translation Runtime State

    /// Translated subtitle text (updated by SubtitleTranslationService)
    var subtitleTranslatedText: String = ""

    /// Current state of subtitle translation
    var subtitleTranslationState: SubtitleTranslationState = .idle

    // MARK: - Permission Status (delegated to PermissionService)

    var hasMicrophonePermission: Bool {
        PermissionService.shared.microphoneGranted
    }

    var hasAccessibilityPermission: Bool {
        PermissionService.shared.accessibilityGranted
    }

    var hasScreenRecordingPermission: Bool {
        PermissionService.shared.screenRecordingGranted
    }

    /// Update permission status — refreshes PermissionService state
    func updatePermissionStatus() {
        PermissionService.shared.refreshAllPermissions()
    }

    // MARK: - Common State
    var isProcessing = false
    var showFloatingWindow = false
    var showFloatingMicButton = false

    let apiKeyManager = APIKeyManager.shared
    let floatingWindowManager = FloatingWindowManager()

    // MARK: - OCR
    let ocrCoordinator = OCRCoordinator()

    // Expose hotKeyService for settings UI
    private(set) var hotKeyService: HotKeyService?
    var realtimeSTTService: RealtimeSTTService? {  // Internal for FloatingMicButtonManager access
        didSet {
            if let realtimeSTTService { resultSourceSTTService = realtimeSTTService }
        }
    }
    /// The session started last. Its trailing results still arrive after it is
    /// stopped and `realtimeSTTService` is cleared; results from earlier sessions
    /// are ignored.
    private weak var resultSourceSTTService: RealtimeSTTService?
    private var isLoadingPreferences = false  // Flag to prevent saving during load
    private var savePreferencesWorkItem: DispatchWorkItem?  // Debounce coalescing for savePreferences
    private var willTerminateObserver: NSObjectProtocol?  // Flushes pending preference save on quit
    private var ttsService: TTSService?
    var recordingPreparationMessage: String?
    /// Whether sound from the audio input has arrived in this recording.
    private(set) var hasAudioInput = false
    @ObservationIgnored private var audioInputObserver: AnyCancellable?
    private var recordingStartTask: Task<Void, Never>?
    private var fileTranscriptionTask: Task<Void, Never>?

    private let persistsPreferences: Bool
    var sttServiceFactory: (RealtimeSTTProvider) -> RealtimeSTTService = { RealtimeSTTFactory.makeService(for: $0) }
    var ttsServiceFactory: (TTSProvider) -> TTSService = { TTSFactory.makeService(for: $0) }
    /// The text selected in the panel in use; replaced in tests.
    var panelSelection: () -> String? = { PanelTextViewHolder.shared.textView?.selectionInUse() }

    init(startServices: Bool = true) {
        persistsPreferences = startServices
        audioInputObserver = AudioLevelMonitor.shared.$hasInput.removeDuplicates().sink { [weak self] in self?.hasAudioInput = $0 }
        setupOCRCallbacks()
        guard startServices else { return }
        loadPreferences()
        // Record first launch date if not already set
        if firstLaunchDate == nil {
            firstLaunchDate = Date()
        }
        refreshVoiceCachesInBackground()
        prefetchAvailableAppsInBackground()
        updatePermissionStatus()
        // Pre-cache macOS Translation language availability
        checkMacOSTranslationLanguageAvailability()

        // Flush any pending debounced preference save on quit, otherwise the
        // last change made inside the 0.3s debounce window would be lost
        willTerminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.flushPendingPreferencesSave()
            }
        }
    }

    private func setupOCRCallbacks() {
        ocrCoordinator.onTextRecognized = { [weak self] text in
            guard let self = self else { return }
            // Show recognized text in TTS panel without auto-speaking
            // OCR results often need correction, so we always wait for user action
            // A transcription started meanwhile goes on, and a text being translated or saved stays;
            // the text read is shown when the speech panel opens next. It cannot be read again,
            // so it is kept like the user's own text and no selection takes its place.
            guard !self.isTranscriptionBusy, self.canSpeakPanelText else { return self.keptSpeechTexts.keep(text) }
            self.showTTSPanelWithText(text)
        }

        ocrCoordinator.onError = { [weak self] error in
            if let self, self.reopensSpeechPanel, !self.isTranscriptionBusy, !self.showFloatingWindow, !self.showTTSWindow {
                self.showTTSPanel()
            }
            if let error = error {
                dprint("OCR Error: \(error.localizedDescription)")
                let isEmpty = if case OCRService.OCRError.noTextFound = error { true } else { false }
                BriefNotice.shared.show(
                    title: NSLocalizedString("Could Not Read the Screen", comment: "Screen text failure"),
                    message: isEmpty
                        ? NSLocalizedString("No text was found in the selected area.", comment: "Screen text failure")
                        : NSLocalizedString("The text in the selected area could not be read.", comment: "Screen text failure"))
            }
        }
    }

    /// Refresh voice caches in background (non-blocking)
    private func refreshVoiceCachesInBackground() {
        // Check cache status on main actor first
        let shouldRefreshElevenLabs = TTSVoiceCache.shared.isCacheExpired(for: .elevenLabs)

        Task.detached(priority: .background) {
            // Refresh ElevenLabs voices if cache is expired or empty
            if shouldRefreshElevenLabs {
                await ElevenLabsTTS.fetchAndCacheVoices()
            }
        }
    }

    /// Prefetch available apps for App Audio in background (non-blocking)
    /// This preloads SCShareableContent and app icons to avoid delay on first menu open
    private func prefetchAvailableAppsInBackground() {
        Task {
            await systemAudioCaptureService.refreshAvailableApps()
        }
    }

    func setupHotKey(_ service: HotKeyService) {
        hotKeyService = service
        service.delegate = self
        service.registerAllHotKeys()
    }

    // MARK: - Recording State

    /// The transcription panel's text as the user sees it, before any translation.
    @ObservationIgnored var transcriptionPanelText = ""
    /// Text of a transcription panel that gave way to another feature, shown when it opens again.
    @ObservationIgnored private var keptTranscriptionTexts = KeptTexts()
    /// Whether the latest recording was started by the floating mic rather than the panel.
    var startedByFloatingMic = false

    /// Whether a recording is starting or running.
    var isRecordingActive: Bool { isRecording || transcriptionState == .preparing }
    var isQuickRecording: Bool { isRecordingActive && startedByFloatingMic }
    var isPanelRecording: Bool { isRecordingActive && !startedByFloatingMic }
    /// Whether the floating mic is recording or still has text to paste. Speech has to wait,
    /// because leaving the recording would lose its text.
    var isFloatingMicBusy: Bool { isTranscriptionBusy && startedByFloatingMic && !showFloatingWindow }

    /// Whether a recording, an audio file or a final result is still being worked on.
    /// Nothing else may start a transcription or replace its text meanwhile.
    var isTranscriptionBusy: Bool {
        guard !isRecording, !isProcessing else { return true }
        switch transcriptionState {
        case .preparing, .recording, .transcribingFile, .processing: return true
        case .idle, .result, .error: return false
        }
    }

    /// Whether what the user says now is recorded, also while recognition is still getting ready.
    var isHearing: Bool { isRecordingActive && hasAudioInput && recordingPreparationMessage == nil }

    /// Whether to tell the user to speak: the microphone is on and nothing has been recognized yet.
    var invitesSpeech: Bool {
        isHearing && (startedByFloatingMic ? currentTranscription.isEmpty
            : currentSessionTranscription.isEmpty && selectedAudioInputSourceType == .microphone)
    }

    /// Whether something is being spoken, is paused, or is about to be spoken.
    var isSpeechActive: Bool { ttsState == .loading || ttsState == .speaking || ttsState == .paused }

    /// Whether the open panel stays in front of other apps right now.
    var panelStaysInFront: Bool {
        switch panelStyle {
        case .always: return true
        case .never: return false
        case .whileInUse: return isTranscriptionBusy || isSpeechActive
        }
    }

    /// Stops the recording the way it was started: the floating mic pastes, the panel keeps the text.
    func stopActiveRecording() {
        if isQuickRecording { FloatingMicButtonManager.shared.stopRecording() }
        else if isPanelRecording {
            guard !stopsWhenStarted else { return }
            if transcriptionState == .preparing, isHearing { stopInputWhileStarting(); stopsWhenStarted = true }
            else { stopRecording() }
        }
    }

    /// Whether the panel's recording was stopped after the user was told to speak, but before the
    /// service was ready. It ends once what was said is transcribed.
    @ObservationIgnored private var stopsWhenStarted = false

    func stopInputWhileStarting() {
        realtimeSTTService?.stopInput()
        recordingPreparationMessage = NSLocalizedString("Transcribing...", comment: "STT processing")
    }

    /// Whether the recording shortcut brings the open panel back. A panel hidden for the
    /// subtitles stays hidden, and the shortcut records.
    var bringsPanelBackFirst: Bool {
        floatingWindowManager.isCovered
            && !(floatingWindowManager.isHidden && subtitleModeEnabled && subtitleHidePanelWhenActive)
    }

    func toggleRecording() {
        if isRecordingActive {
            stopActiveRecording()
        } else {
            // If panel is already showing, start recording
            // If panel is not showing, show it first (and optionally start recording based on setting)
            if !showFloatingWindow {
                showSTTPanel()
            } else if bringsPanelBackFirst {
                // As when it opens: the panel comes back, and records if set to
                floatingWindowManager.bringToFront()
                if sttAutoStart { startRecording() }
            } else {
                startRecording()
            }
        }
    }

    // MARK: - Subtitle Mode

    /// Toggle subtitle mode on/off
    func toggleSubtitleMode() {
        subtitleModeEnabled.toggle()
    }

    /// Enable subtitle mode and start recording
    /// Public for AppleScript access
    func showSubtitleMode() {
        subtitleModeEnabled = true
        // Start recording if not already recording (subtitle needs recording to display)
        if !isRecording {
            startRecording()
        }
    }

    func toggleSTTPanelVisibility() {
        if showFloatingWindow && !floatingWindowManager.isCovered { hideSTTPanel() }
        else { showSTTPanel(allowAutoStart: false) }
    }

    func toggleTTSPanelVisibility() {
        if showTTSWindow && !floatingWindowManager.isCovered { hideTTSPanel() }
        else { showTTSPanel() }
    }

    func hideSTTPanel() {
        guard showFloatingWindow else { return }
        cancelRecording()
    }

    func hideTTSPanel() {
        guard showTTSWindow else { return }
        closeTTSWindow()
    }

    func hideSubtitleMode() {
        guard subtitleModeEnabled else { return }
        stopActiveRecording()
        subtitleModeEnabled = false
    }

    /// Toggle floating mic button visibility
    func toggleFloatingMicButton() {
        showFloatingMicButton.toggle()
        if showFloatingMicButton {
            FloatingMicButtonManager.shared.show(appState: self)
        } else {
            FloatingMicButtonManager.shared.hide()
        }
    }

    /// Toggle quick transcription (start/stop recording via floating mic button)
    func toggleQuickTranscription() {
        let manager = FloatingMicButtonManager.shared

        // If floating mic button is not visible, show it first
        if !showFloatingMicButton {
            showFloatingMicButton = true
            manager.show(appState: self)
        }

        // Toggle recording
        manager.toggleRecording()
    }

    func toggleCommandPalette() {
        CommandPaletteManager.shared.toggle(appState: self)
    }

    /// Update subtitle overlay visibility based on current state
    private func updateSubtitleOverlay() {
        if subtitleModeEnabled {
            SubtitleOverlayManager.shared.show(appState: self)
            // Optionally hide STT panel
            if subtitleHidePanelWhenActive {
                floatingWindowManager.temporarilyHideWindow()
            }
        } else {
            SubtitleOverlayManager.shared.hide()
            // Show STT panel again if it was hidden
            if subtitleHidePanelWhenActive && showFloatingWindow {
                floatingWindowManager.bringToFront()
            }
        }
    }

    /// Show STT panel without starting recording (user can then click record button)
    /// Public for AppleScript access
    func showSTTPanel(allowAutoStart: Bool = true) {
        guard !isProcessing, !isQuickRecording, transcriptionState != .processing else { return }
        if showFloatingWindow {
            floatingWindowManager.bringToFront()
            return
        }

        // Mutual exclusivity: close TTS panel and stop TTS if active
        if showTTSWindow || isSpeechActive {
            leaveSpeechPanel()
        }

        // Reset translation state when switching panels
        if translationState.isTranslated {
            translationState = .idle
            originalTextBeforeTranslation = ""
            savedTTSLanguageBeforeTranslation = nil
        }

        // Note: Don't auto-sync translation provider - let user's choice persist

        currentTranscription = keptTranscriptionTexts.takeLast().text
        currentSessionTranscription = ""
        transcriptionState = .idle

        // Show the panel
        showFloatingWindowWithState()

        // Auto-start recording if setting is enabled
        if allowAutoStart && sttAutoStart {
            startRecording()
        }
    }

    /// Closes whichever panel is open for the floating mic and keeps its text.
    func leavePanels() {
        if showFloatingWindow { leaveTranscriptionPanel() }
        if showTTSWindow || isSpeechActive { leaveSpeechPanel() }
    }

    /// Closes the transcription panel for another feature. Text that the history does not
    /// hold is kept for the next opening.
    private func leaveTranscriptionPanel() {
        let text = showFloatingWindow ? transcriptionPanelText : ""
        cancelRecording()
        keepUnlessInHistory(text)
    }

    func keepUnlessInHistory(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !TranscriptionHistoryService.shared.allEntries.contains(where: { $0.text == trimmed }) else { return }
        keptTranscriptionTexts.keep(text)
    }

    /// Closes the speech panel for another feature and keeps its text for the next opening.
    private func leaveSpeechPanel() {
        let text = showTTSWindow ? speechPanelText : ttsText
        selectionCopyTask?.cancel()
        cancelSaveAudio()
        if translationState.isTranslating { cancelTranslation() }
        revertToOriginalText()
        originalTextBeforeTranslation = ""
        stopTTS()
        floatingWindowManager.hideFloatingWindow()
        showTTSWindow = false
        ttsText = ""
        speechPanelText = ""
        keptSpeechTexts.keep(text, isDraft: text != loadedSpeechText)
    }

    private func restoreSpeechText() {
        guard ttsText.isEmpty, speechPanelText.isEmpty else { return }
        let last = keptSpeechTexts.takeLast()
        ttsText = last.text
        loadedSpeechText = last.isDraft ? "" : last.text
    }

    /// Before other text comes in: ends a translation of the text shown and keeps what the user wrote.
    private func replaceSpeechText(with text: String) {
        if translationState.isTranslating { cancelTranslation() }
        if showTTSWindow, speechPanelText != loadedSpeechText { keptSpeechTexts.keep(speechPanelText) }
        if !text.isEmpty { keptSpeechTexts.dropFetched() }
        ttsText = text
        loadedSpeechText = text
        speechTextRevision += 1
    }

    /// Ends a running or shown translation, so that new speech is added to the original text.
    func returnToOriginalText() {
        // A late result of the last recording must not replace the text it is added to.
        resultSourceSTTService = nil
        if translationState.isTranslating { cancelTranslation() }
        revertToOriginalText()
    }

    /// Takes over text typed in the panel; a late result of the last recording no longer replaces it.
    func editTranscription(_ text: String) {
        resultSourceSTTService = nil
        currentTranscription = text
    }

    /// Shows a past transcription. Text already in the panel comes back with Undo.
    func openHistoryEntry(_ entry: TranscriptionHistoryEntry) {
        guard !isTranscriptionBusy else { return }
        // A late result of the last recording must not replace the text opened here.
        resultSourceSTTService = nil
        let wasOpen = showFloatingWindow
        showSTTPanel(allowAutoStart: false)
        transcriptionPanelID = UUID()
        guard wasOpen, let textView = PanelTextViewHolder.shared.textView else {
            keepUnlessInHistory(wasOpen ? transcriptionPanelText : currentTranscription)
            currentTranscription = entry.text
            transcriptionState = .result(entry.text)
            return
        }
        if translationState.isTranslating { cancelTranslation() }
        if translationState.isTranslated {
            let original = originalTextBeforeTranslation
            // Cleared first, so the panel does not put the original back over the new text.
            originalTextBeforeTranslation = ""
            revertToOriginalText()
            textView.string = original
        }
        transcriptionState = .idle
        textView.replaceAllText(with: entry.text)
    }

    /// Start recording (can be called from panel button or auto-start)
    func startRecording() {
        guard !isTranscriptionBusy else { return }
        cancelSelectionCopy()
        let feature: PermissionFeature = selectedAudioInputSourceType == .microphone ? .microphoneRecording : .systemAudioRecording
        guard PermissionService.shared.ensureAccess(for: feature) else { return }

        // Mutual exclusivity: close TTS panel and stop TTS if active
        if showTTSWindow || isSpeechActive {
            leaveSpeechPanel()
        }

        // Note: Don't auto-sync translation provider - let user's choice persist

        returnToOriginalText()
        startedByFloatingMic = false
        recordingDuration = 0
        if !showFloatingWindow { currentTranscription = "" }

        // Reset session transcription for subtitle display
        currentSessionTranscription = ""

        // Reset subtitle translation state
        subtitleTranslatedText = ""
        subtitleTranslationState = .idle
        SubtitleTranslationService.shared.reset()


        // IMMEDIATELY show preparing state for instant user feedback
        transcriptionState = .preparing

        // Show floating window immediately so user sees "Starting..."
        if !showFloatingWindow {
            showFloatingWindowWithState()
        }

        // Start realtime STT (audio capture and connection)
        recordingPreparationMessage = nil
        stopsWhenStarted = false
        recordingStartTask = Task {
            await startRealtimeSTT()
            guard !Task.isCancelled else { return }

            // After audio capture has started, update UI state on main thread.
            // If startRealtimeSTT failed it sets transcriptionState to .error; in that
            // case we must NOT flip isRecording to true, otherwise the menu bar shows
            // "録音中" while the panel shows the error and a Record button.
            await MainActor.run {
                // If recording was cancelled while preparing (e.g. the panel was
                // closed), cancelRecording() has already reset the state to .idle
                // without stopping the STT service (isRecording is still false at
                // that point). Abort here so recording doesn't start after cancel.
                if transcriptionState == .idle {
                    realtimeSTTService?.stopListening()
                    realtimeSTTService = nil
                    if systemAudioCaptureService.isCapturing {
                        Task {
                            await systemAudioCaptureService.stopCapturing()
                        }
                    }
                    return
                }
                if case .error = transcriptionState {
                    return
                }
                isRecording = true
                transcriptionState = .recording

                startDurationTimer()

                // Show subtitle overlay if enabled
                if subtitleModeEnabled {
                    SubtitleOverlayManager.shared.show(appState: self)
                    if subtitleHidePanelWhenActive {
                        floatingWindowManager.temporarilyHideWindow()
                    }
                }
            }
            if stopsWhenStarted, isRecording, let service = realtimeSTTService {
                await STTFinalization.wait(for: service)
                // The panel adds the last result while the recording is still on
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, realtimeSTTService === service else { return }
                stopRecording()
            }
        }
    }

    private func startRealtimeSTT() async {
        guard !Task.isCancelled else { return }
        // Clean up any existing service before creating a new one (defensive measure)
        realtimeSTTService?.stopListening()
        realtimeSTTService = nil

        // Create realtime STT service
        realtimeSTTService = sttServiceFactory(selectedRealtimeProvider)
        realtimeSTTService?.delegate = self

        // Apply selected model if set
        if !selectedRealtimeSTTModel.isEmpty {
            realtimeSTTService?.selectedModel = selectedRealtimeSTTModel
        }

        // Apply selected language if set
        if !selectedSTTLanguage.isEmpty {
            realtimeSTTService?.selectedLanguage = selectedSTTLanguage
        }

        // Keep the requested source; missing access is handled before recording starts.
        let effectiveSourceType = selectedAudioInputSourceType

        switch effectiveSourceType {
        case .microphone:
            realtimeSTTService?.audioSource = .microphone
            realtimeSTTService?.audioInputDeviceUID = selectedAudioInputDeviceUID
        case .systemAudio, .applicationAudio:
            realtimeSTTService?.audioSource = .external
            systemAudioCaptureService.delegate = self
        }

        // Apply VAD auto-stop settings
        realtimeSTTService?.vadMinimumRecordingTime = vadMinimumRecordingTime
        realtimeSTTService?.vadSilenceDuration = vadSilenceDuration

        guard let startingService = realtimeSTTService else { return }
        do {
            try await startingService.startListening()
            guard realtimeSTTService === startingService else { startingService.stopListening(); return }
            try Task.checkCancellation()

            // Start system audio capture if needed
            if effectiveSourceType == .systemAudio {
                try await systemAudioCaptureService.startCapturingSystemAudio()
            } else if effectiveSourceType == .applicationAudio, !selectedAudioAppBundleID.isEmpty {
                try await systemAudioCaptureService.startCapturingAppAudio(bundleID: selectedAudioAppBundleID)
            }
        } catch {
            startingService.stopListening()
            guard realtimeSTTService === startingService else { return }
            if !Task.isCancelled { transcriptionState = .error(error.localizedDescription) }
        }
    }

    /// Start realtime STT for quick mode (floating mic button) with external delegate
    func startRealtimeSTTForQuickMode(delegate: RealtimeSTTDelegate) async -> Bool {
        guard !Task.isCancelled else { return false }
        guard PermissionService.shared.ensureAccess(for: .microphoneRecording) else {
            transcriptionState = .error(NSLocalizedString("Microphone access is needed to record speech. You can still use text to speech without it.", comment: "Recording permission guidance"))
            return false
        }
        // Clean up any existing service before creating a new one (defensive measure)
        realtimeSTTService?.stopListening()
        realtimeSTTService = nil

        // Create realtime STT service
        realtimeSTTService = sttServiceFactory(selectedRealtimeProvider)
        realtimeSTTService?.delegate = delegate

        // Apply selected model if set
        if !selectedRealtimeSTTModel.isEmpty {
            realtimeSTTService?.selectedModel = selectedRealtimeSTTModel
        }

        // Apply selected language if set
        if !selectedSTTLanguage.isEmpty {
            realtimeSTTService?.selectedLanguage = selectedSTTLanguage
        }

        // Quick mode always uses microphone
        realtimeSTTService?.audioSource = .microphone
        realtimeSTTService?.audioInputDeviceUID = selectedAudioInputDeviceUID

        // Apply VAD auto-stop settings
        realtimeSTTService?.vadMinimumRecordingTime = vadMinimumRecordingTime
        realtimeSTTService?.vadSilenceDuration = vadSilenceDuration

        guard let startingService = realtimeSTTService else { return false }
        do {
            try await startingService.startListening()
            guard realtimeSTTService === startingService else { startingService.stopListening(); return false }
            return startingService.isListening
        } catch is CancellationError {
            // Cancellation leaves the state chosen by stop/cancel intact. The microphone may
            // have started after the cancellation.
            startingService.stopListening()
            return false
        } catch {
            startingService.stopListening()
            guard realtimeSTTService === startingService else { return false }
            transcriptionState = .error(error.localizedDescription)
            return false
        }
    }

    func startDurationTimer() {
        stopDurationTimer()
        recordingDuration = 0
        recordingStartTime = Date()
        durationTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, let startTime = self.recordingStartTime else { return }
                self.recordingDuration = Date().timeIntervalSince(startTime)
            }
        }
    }

    /// Stop and clean up the recording duration timer
    private func stopDurationTimer() {
        durationTimer?.invalidate()
        durationTimer = nil
        recordingStartTime = nil
    }

    func stopRecording() {
        let wasRecording = isRecording
        stopsWhenStarted = false
        recordingStartTask?.cancel()
        recordingStartTask = nil
        recordingPreparationMessage = nil
        isRecording = false

        // Stop duration timer
        stopDurationTimer()

        // All providers now use realtime streaming - immediate result
        realtimeSTTService?.stopListening()
        realtimeSTTService = nil

        // If we have transcription, show result state and save to history
        if !currentTranscription.isEmpty {
            // Saved first: the state change may leave a service whose key was removed
            if wasRecording {
                saveToHistory(currentTranscription)
            }
            transcriptionState = .result(currentTranscription)
        } else {
            transcriptionState = .idle
        }

        // Stop system audio capture if active
        if systemAudioCaptureService.isCapturing {
            Task {
                await systemAudioCaptureService.stopCapturing()
            }
        }

        // Stopping leaves the subtitle and its text visible. Closing is a separate action.

    }

    private func saveToHistory(_ text: String) {
        guard persistsPreferences else { return }
        HistoryAlert.reportingFailure(NSLocalizedString("Could Not Save to the History", comment: "History failure title")) {
            try TranscriptionHistoryService.shared.addEntry(text: text, provider: selectedRealtimeProvider.rawValue)
        }
    }

    /// Stop recording and immediately insert the text
    func stopRecordingAndInsert(_ text: String) {
        // Stop recording first
        recordingStartTask?.cancel()
        recordingStartTask = nil
        isRecording = false
        stopDurationTimer()
        realtimeSTTService?.stopListening()
        realtimeSTTService = nil
        transcriptionState = .idle

        // Stop system audio capture if active
        if systemAudioCaptureService.isCapturing {
            Task {
                await systemAudioCaptureService.stopCapturing()
            }
        }

        // Hide subtitle overlay asynchronously
        Task { @MainActor in
            SubtitleOverlayManager.shared.hide()
        }

        // Then hide window and paste
        hideWindowAndPaste(text)
    }

    /// Changes with each new text in the transcription panel, so that a file dropped on the last one is not added to it.
    @ObservationIgnored private(set) var transcriptionPanelID = UUID()

    private func showFloatingWindowWithState() {
        transcriptionPanelID = UUID()
        floatingWindowManager.showFloatingWindow(
            appState: self,
            onConfirm: { [weak self] text in
                self?.hideWindowAndPaste(text)
            },
            onCancel: { [weak self] in
                self?.cancelRecording()
            }
        )
        showFloatingWindow = true
    }

    /// Cancel recording without inserting any text (called when panel is closed)
    func cancelRecording() {
        fileTranscriptionTask?.cancel()
        fileTranscriptionTask = nil
        if showFloatingWindow, translationState.isTranslating { cancelTranslation() }
        recordingStartTask?.cancel()
        recordingStartTask = nil
        recordingPreparationMessage = nil
        if isRecording || transcriptionState == .preparing {
            realtimeSTTService?.stopListening()
            realtimeSTTService = nil
            isRecording = false

            // Stop duration timer
            stopDurationTimer()

            // Hide subtitle overlay asynchronously
            Task { @MainActor in
                SubtitleOverlayManager.shared.hide()
            }

            // Stop system audio capture if active
            if systemAudioCaptureService.isCapturing {
                Task {
                    await systemAudioCaptureService.stopCapturing()
                }
            }
        }
        transcriptionState = .idle
        currentTranscription = ""
        currentSessionTranscription = ""
        transcriptionPanelText = ""
        floatingWindowManager.hideFloatingWindow()
        showFloatingWindow = false
    }

    private static func paste(_ text: String, into target: NSRunningApplication?) async -> PasteResult {
        if let target { return await ClipboardService.shared.copyAndPaste(text, into: target) }
        return ClipboardService.shared.copyWithoutTarget(text)
    }

    private func hideWindowAndPaste(_ text: String) {
        // Apply text replacement rules
        let processedText = TextReplacementService.shared.applyReplacements(to: text)

        // Validate paste destination before proceeding
        let status = floatingWindowManager.validatePasteDestination()
        if status != .valid {
            // Destination is invalid - alert is shown by validatePasteDestination
            // Don't close the window, let user select a new destination
            return
        }

        // The panel stays open with the text when it cannot be copied
        guard ClipboardService.shared.copyToClipboard(processedText) else { return }

        let target = floatingWindowManager.pasteTarget

        // Activate the selected window before hiding
        let activated = floatingWindowManager.activateSelectedWindow()

        if closePanelAfterPaste {
            // Close panel and paste (original behavior)
            floatingWindowManager.hideFloatingWindow(skipActivation: activated)
            showFloatingWindow = false
            transcriptionState = .idle

            // Delay paste to allow window to close and focus to switch
            let delay = activated ? 0.4 : 0.3
            Task {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                if await Self.paste(processedText, into: target) == .notCopied { keepUnlessInHistory(text) }
            }
        } else {
            // Keep panel open: paste and return focus to panel
            transcriptionState = .idle

            // Temporarily hide panel to allow paste
            floatingWindowManager.temporarilyHideWindow()

            // Delay paste to allow focus to switch
            let delay = activated ? 0.3 : 0.2
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                _ = await Self.paste(processedText, into: target)

                // Bring panel back after paste completes
                try? await Task.sleep(nanoseconds: 200_000_000) // 200ms
                await MainActor.run {
                    self?.floatingWindowManager.bringToFront()
                }
            }
        }
    }

    // MARK: - TTS Methods

    /// Opens the speech panel with `text`, or with the text it last had when there is none.
    private func startTTS(with text: String?) {
        // A text being translated or saved stays the panel's until that is done
        guard !isFloatingMicBusy, canSpeakPanelText else { return NSSound.beep() }

        // Mutual exclusivity: close STT panel and cancel recording if active
        if showFloatingWindow || isRecordingActive {
            leaveTranscriptionPanel()
        }

        // Stop any existing TTS before starting a new session
        stopTTSPlayback()

        let text = text ?? ""
        // Text already in the panel comes back when nothing is selected.
        if text.isEmpty, showTTSWindow { keptSpeechTexts.keep(speechPanelText, isDraft: speechPanelText != loadedSpeechText) }
        replaceSpeechText(with: text)
        speechPanelText = text
        ttsState = .idle
        if !showTTSWindow || !floatingWindowManager.isVisible {
            showTTSFloatingWindow()
        } else {
            floatingWindowManager.bringToFront()
        }

        if text.isEmpty {
            restoreSpeechText()
        } else if ttsAutoSpeak {
            speakCurrentText()
        }
    }

    /// Show TTS panel with text, respecting auto-speak setting
    func startTTSWithText(_ text: String) {
        guard !text.isEmpty else { return }

        // Show panel with text
        showTTSPanelWithText(text)

        // Auto-speak if setting is enabled
        if ttsAutoSpeak {
            speakCurrentText()
        }
    }

    /// Show TTS panel with text without speaking (user can click Speak button)
    func showTTSPanelWithText(_ text: String) {
        guard !text.isEmpty else { return }
        dprint("TTS: showTTSPanelWithText, text length: \(text.count)")

        // Shown when the speech panel opens next.
        guard !isFloatingMicBusy else { return keptSpeechTexts.keep(text, isDraft: false) }

        // Mutual exclusivity: close STT panel and cancel recording if active
        if showFloatingWindow || isRecordingActive {
            leaveTranscriptionPanel()
        }

        // Stop any existing TTS
        stopTTSPlayback()

        replaceSpeechText(with: text)
        ttsState = .idle

        // Always ensure window is shown and brought to front
        if !showTTSWindow || !floatingWindowManager.isVisible {
            showTTSFloatingWindow()
        } else {
            floatingWindowManager.bringToFront()
        }
    }

    /// Speak the current ttsText (can be called from panel button)
    func speakCurrentText() {
        guard canSpeakPanelText else { return }
        speak(ttsText)
    }

    /// The speech panel's text is spoken or saved only while it is not about to change:
    /// not while it is translated, and speech does not start beside a file being prepared.
    /// A translation in the transcription panel ends when speech takes over.
    var canSpeakPanelText: Bool { !(showTTSWindow && translationState.isTranslating) && !isSavingAudio }

    /// Speaks a text without changing the one in the speech panel.
    func speak(_ text: String) {
        guard !text.isEmpty else { return }
        dprint("TTS: speak, text length: \(text.count), provider: \(selectedTTSProvider.rawValue)")


        let cacheKey = synthesisKey(for: text)
        let kept = keptSpeech.flatMap { kept in
            cacheKey.canPlay(audioFor: kept.key) && (0.25...4.0).contains(selectedTTSSpeed / kept.speed) ? kept : nil
        }
        keptSpeech = kept
        stopTTSPlayback()
        // Audio that is kept starts at once, so nothing is said to be generated.
        ttsState = kept == nil ? .loading : .speaking

        // Apply text replacement rules before speaking
        let processedText = TextReplacementService.shared.applyReplacements(to: text)

        // Start TTS playback
        ttsService = kept.map(speechReplayFactory) ?? ttsServiceFactory(selectedTTSProvider)
        ttsService?.delegate = self
        ttsService?.selectedVoice = selectedTTSVoice
        if !selectedTTSModel.isEmpty {
            ttsService?.selectedModel = selectedTTSModel
        }
        ttsService?.selectedSpeed = selectedTTSSpeed
        if !selectedTTSLanguage.isEmpty {
            ttsService?.selectedLanguage = selectedTTSLanguage
        }
        ttsService?.audioOutputDeviceUID = selectedAudioOutputDeviceUID

        let generation = ttsGeneration
        guard let service = ttsService else { return }

        ttsPlaybackTask = Task {
            guard !Task.isCancelled, ttsGeneration == generation, ttsService === service else { return }
            do {
                try await service.speak(text: processedText)
                guard !Task.isCancelled, ttsGeneration == generation, ttsService === service else { return }
                // Audio finished after the speech ended is not held without the panel either
                if !showTTSWindow, !isSpeechActive { service.clearAudioCache() }
                // Kept audio stays as it was made: its key tells the speed a saved file would have
                if kept == nil, showTTSWindow, let audio = service.lastAudioData, !audio.isEmpty {
                    keptSpeech = KeptSpeech(key: cacheKey, audio: audio, fileExtension: service.audioFileExtension, speed: service.lastAudioSpeed)
                }
            } catch {
                guard !Task.isCancelled, ttsGeneration == generation, ttsService === service else { return }
                // Audio that could not be played again is made anew next time
                keptSpeech = nil
                // The service has already reported why it gave up the speech
                if error is CancellationError { return }
                service.stop()
                ttsState = .error(error.localizedDescription)
            }
        }
    }

    func pauseResumeTTS() {
        guard let service = ttsService else { return }
        if service.isPaused {
            guard canSpeakPanelText else { return }
            service.resume()
            // Resuming can fail at once (the audio output changed while paused) and
            // report an error; keep that rather than showing "speaking".
            if ttsState == .paused { ttsState = .speaking }
        } else if service.isSpeaking {
            service.pause()
            ttsState = .paused
        }
    }

    /// Stop TTS playback without resetting UI state (used internally)
    private func stopTTSPlayback() {
        ttsGeneration = UUID()
        ttsPlaybackTask?.cancel()
        ttsPlaybackTask = nil
        ttsService?.delegate = nil
        ttsService?.stop()
        ttsService?.clearAudioCache()
        ttsService = nil
    }

    func stopTTS() {
        stopTTSPlayback()
        ttsState = .idle

        // Ensure window state flag is in sync (in case stopTTS is called directly)
        if showTTSWindow && !floatingWindowManager.isVisible {
            showTTSWindow = false
        }
    }

    /// Task for save audio operation (to allow cancellation)
    private var saveAudioTask: Task<Void, Never>?

    /// Synthesize and save TTS audio
    /// - Reuses complete audio only when every synthesis input matches
    /// - Otherwise synthesizes new audio using non-streaming mode before saving
    func synthesizeAndSaveTTSAudio(_ text: String) {
        guard !text.isEmpty, canSpeakPanelText else { return }

        // Complete audio made for the same text and settings is saved as it is
        let cacheKey = synthesisKey(for: text)
        if let kept = keptSpeech, cacheKey.canPlay(audioFor: kept.key),
           kept.speed == selectedTTSProvider.savedAudioSpeed(for: selectedTTSSpeed) {
            showSavePanel(with: kept.audio, fileExtension: kept.fileExtension)
            return
        }
        // An earlier error would hide that the file is being prepared
        if case .error = ttsState { ttsState = .idle }

        // Cancel any existing save task
        saveAudioTask?.cancel()

        // Need to synthesize new audio
        isSavingAudio = true

        // Create a new TTS service for synthesis (don't disturb current playback state)
        let saveService = ttsServiceFactory(selectedTTSProvider)
        saveService.selectedVoice = selectedTTSVoice
        if !selectedTTSModel.isEmpty {
            saveService.selectedModel = selectedTTSModel
        }
        saveService.selectedSpeed = selectedTTSSpeed
        if !selectedTTSLanguage.isEmpty {
            saveService.selectedLanguage = selectedTTSLanguage
        }

        // IMPORTANT: Use non-streaming mode for save operations
        // This ensures audio is fully generated before playback starts,
        // allowing us to stop playback and get complete audio data
        saveService.useStreamingMode = false


        saveAudioTask = Task { @MainActor in
            defer {
                // Clean up
                saveService.stop()
                saveService.clearAudioCache()
            }

            do {
                // Apply text replacement rules before synthesis
                let processedText = TextReplacementService.shared.applyReplacements(to: text)

                // Synthesize audio (this will start playback, but we'll stop it immediately)
                try await saveService.speak(text: processedText)

                // Whoever cancelled this save set `isSavingAudio`, which may
                // already belong to the next one.
                guard !Task.isCancelled else { return }
                self.isSavingAudio = false

                // Stop playback immediately - we only want the audio data, not playback
                saveService.stop()

                // Check if TTS window is still open before showing save panel
                guard self.showTTSWindow else { return }

                // Get the audio data
                if let audioData = saveService.lastAudioData, !audioData.isEmpty {
                    self.keptSpeech = KeptSpeech(key: cacheKey, audio: audioData, fileExtension: saveService.audioFileExtension, speed: saveService.lastAudioSpeed)
                    self.showSavePanel(with: audioData, fileExtension: saveService.audioFileExtension)
                } else {
                    self.reportSaveFailure(TTSError.notGenerated.localizedDescription)
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.isSavingAudio = false
                self.reportSaveFailure(error.localizedDescription)
            }
        }
    }

    /// A failed save leaves speech that is under way as it is, with its controls.
    private func reportSaveFailure(_ message: String) {
        if isSpeechActive {
            BriefNotice.shared.show(title: NSLocalizedString("Could Not Save Audio", comment: "Audio save error alert title"), message: message)
        } else {
            ttsState = .error(message)
        }
    }

    /// Cancel any ongoing save audio operation
    func cancelSaveAudio() {
        saveAudioTask?.cancel()
        saveAudioTask = nil
        isSavingAudio = false
    }

    /// Show save panel with the given audio data
    private func showSavePanel(with audioData: Data, fileExtension: String) {
        // Dispatch to next run loop to avoid any blocking issues
        DispatchQueue.main.async {
            let savePanel = NSSavePanel()
            savePanel.allowedContentTypes = [.audio]
            savePanel.nameFieldStringValue = "tts_audio.\(fileExtension)"
            savePanel.title = NSLocalizedString("Save Audio", comment: "Save panel title")
            savePanel.message = NSLocalizedString("Choose a location to save the audio file", comment: "Save panel message")

            // Configure save panel to appear above all floating panels
            WindowLevelCoordinator.configureSavePanel(savePanel)

            WindowPresentation.panel(savePanel) { response in
                if response == .OK, let url = savePanel.url {
                    do {
                        try audioData.write(to: url)
                        dprint("Audio saved to: \(url.path)")

                    } catch {
                        dprint("Failed to save audio: \(error)")

                        // Notify the user - the save panel already closed, so without
                        // this alert the failure would be completely silent
                        let alert = NSAlert()
                        alert.messageText = NSLocalizedString("Could Not Save Audio", comment: "Audio save error alert title")
                        alert.informativeText = error.localizedDescription
                        alert.alertStyle = .warning
                        alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))

                        // Configure alert to appear above floating panels
                        // Presented as a sheet on the active window.

                        WindowPresentation.alert(alert)
                    }
                }
            }
        }
    }

    /// Show TTS panel without text (for manual input)
    /// Public for AppleScript access
    func showTTSPanel() {
        guard !isFloatingMicBusy else { return NSSound.beep() }
        if showTTSWindow {
            floatingWindowManager.bringToFront()
            return
        }
        stopTTS()
        // Mutual exclusivity: close STT panel and cancel recording if active
        if showFloatingWindow || isRecordingActive {
            leaveTranscriptionPanel()
        }

        ttsText = ""
        speechPanelText = ""
        restoreSpeechText()
        ttsState = .idle
        showTTSFloatingWindow()
    }

    private func showTTSFloatingWindow() {
        // Reset translation state when switching panels
        if translationState.isTranslating { cancelTranslation() }
        if translationState.isTranslated {
            translationState = .idle
            originalTextBeforeTranslation = ""
            savedTTSLanguageBeforeTranslation = nil
        }

        // Note: Don't auto-sync translation provider - let user's choice persist

        floatingWindowManager.showTTSFloatingWindow(
            appState: self,
            onClose: { [weak self] in
                self?.closeTTSWindow()
            }
        )
        showTTSWindow = true
    }

    private func closeTTSWindow() {
        // Cancel any ongoing save operation
        cancelSaveAudio()
        selectionCopyTask?.cancel()
        if translationState.isTranslating { cancelTranslation() }
        stopTTS()
        floatingWindowManager.hideFloatingWindow()
        showTTSWindow = false
        ttsText = ""
        speechPanelText = ""
    }

    // MARK: - OCR Methods

    /// Whether the speech panel was open when the selection started; it comes back if no text is read.
    @ObservationIgnored private var reopensSpeechPanel = false

    /// Start OCR region selection
    func startOCR() {
        guard !ocrCoordinator.isSelecting, !ocrCoordinator.isProcessing else { return }
        // Starting speech would drop a transcription
        guard !isFloatingMicBusy, !isTranscriptionBusy else { return NSSound.beep() }
        guard PermissionService.shared.ensureAccess(for: .ocr) else { return }
        reopensSpeechPanel = showTTSWindow
        // Close any open STT or TTS panels first
        if showFloatingWindow || isRecordingActive {
            leaveTranscriptionPanel()
        }
        if showTTSWindow || isSpeechActive {
            leaveSpeechPanel()
        }

        // Start OCR selection
        ocrCoordinator.startSelection()
    }

    /// Cancel OCR operation
    func cancelOCR() {
        ocrCoordinator.cancel()
    }

    // MARK: - Translation Methods

    /// Translate text to target language
    /// - Parameters:
    ///   - text: Text to translate
    ///   - targetLanguage: Target language
    ///   - sourceLanguage: Source language (nil for auto-detect)
    func translateText(_ text: String, to targetLanguage: LanguageCode, from sourceLanguage: LanguageCode? = nil) {
        // A file being prepared is of the text as it is
        guard !isSavingAudio else { return }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            dprint("Translation: Empty text, skipping")

            return
        }
        guard translationState != .translating else {
            dprint("Translation: Already translating, skipping")

            return
        }

        // Cancel any existing translation task and service (defensive)
        translationTask?.cancel()
        translationTask = nil
        translationService?.cancel()
        translationService = nil
        dprint("Translation: Starting translation to \(targetLanguage.displayName)")
        dprint("Translation: Text length = \(text.count)")


        // Save original text and TTS language for reverting
        originalTextBeforeTranslation = text
        savedTTSLanguageBeforeTranslation = selectedTTSLanguage

        // Determine best provider
        let selection = TranslationFactory.selection(for: targetLanguage, preferredProvider: translationProvider,
                                                     savedModel: selectedTranslationModel)
        let provider = selection.provider
        dprint("Translation: Using provider = \(provider.displayName)")


        translationState = .translating
        translationService = TranslationFactory.makeService(for: provider, model: selection.modelID)

        translationTask = Task { @MainActor in
            do {
                dprint("Translation: Calling translate API...")


                let result = try await translationService?.translate(
                    text: text,
                    to: targetLanguage,
                    from: sourceLanguage
                )

                // A cancelled translation leaves the state to whoever cancelled it,
                // which may already have started another translation.
                if Task.isCancelled {
                    dprint("Translation: Task was cancelled")
                    return
                }

                if let result = result {
                    dprint("Translation: Success! Result length = \(result.translatedText.count)")

                    endPausedSpeech()
                    translationState = .translated(result.translatedText)
                    translationTargetLanguage = targetLanguage

                    // Update TTS language to match translation target for seamless TTS
                    selectedTTSLanguage = targetLanguage.rawValue
                } else {
                    dprint("Translation: No result returned")

                    translationState = .error(TranslationError.notAvailable.localizedDescription)
                }
            } catch {
                dprint("Translation: Error = \(error.localizedDescription)")

                if !Task.isCancelled {
                    translationState = .error(error.localizedDescription)
                }
            }
        }
    }

    /// Empties the transcription panel's text, so the next recording or file
    /// result starts from nothing rather than after the cleared text.
    func clearTranscription() {
        // A late result from the stopped recording, or a translation still running,
        // would otherwise bring the cleared text back.
        resultSourceSTTService = nil
        transcriptionPanelID = UUID()
        if translationState.isTranslating { cancelTranslation() }
        currentTranscription = ""
        if translationState.isTranslated {
            translationState = .idle
            originalTextBeforeTranslation = ""
        }
    }

    /// Cancel ongoing translation
    func cancelTranslation() {
        translationTask?.cancel()
        translationTask = nil
        translationService?.cancel()
        translationService = nil
        translationState = .idle
    }

    /// Revert to original text before translation
    func revertToOriginalText() {
        guard translationState.isTranslated, !isSavingAudio else { return }

        endPausedSpeech()
        translationState = .idle

        // Restore TTS language
        if let savedLanguage = savedTTSLanguageBeforeTranslation {
            selectedTTSLanguage = savedLanguage
        }
        savedTTSLanguageBeforeTranslation = nil
    }

    /// Check if translation is available for a given language
    func isTranslationAvailable(to targetLanguage: LanguageCode) async -> Bool {
        let provider = TranslationFactory.bestAvailableProvider(
            for: targetLanguage,
            preferredProvider: translationProvider
        )
        let service = TranslationFactory.makeService(for: provider)
        return await service.isAvailable(from: nil, to: targetLanguage)
    }

    /// Check macOS Translation language availability and cache results
    func checkMacOSTranslationLanguageAvailability() {
        #if compiler(>=6.1)
        guard !isCheckingLanguageAvailability else { return }
        isCheckingLanguageAvailability = true

        Task { @MainActor in
            if #available(macOS 15.0, *) {
                let availability = LanguageAvailability()
                // Check from both Japanese and English to cover common use cases
                let sourceLocales = [
                    Locale.Language(identifier: "ja"),
                    Locale.Language(identifier: "en")
                ]
                let allLanguages = LanguageCode.allCases.filter { $0 != .auto }

                for language in allLanguages {
                    guard let targetLocale = language.toLocaleLanguage() else { continue }

                    // Check availability from multiple sources and take the best result
                    var bestStatus: Int = 0  // 0 = unsupported
                    for sourceLocale in sourceLocales {
                        // Skip same language pair
                        if sourceLocale.languageCode == targetLocale.languageCode {
                            continue
                        }

                        let status = await availability.status(from: sourceLocale, to: targetLocale)
                        let statusInt: Int
                        switch status {
                        case .installed:
                            statusInt = 2
                        case .supported:
                            statusInt = 1
                        case .unsupported:
                            statusInt = 0
                        @unknown default:
                            statusInt = 0
                        }

                        // Keep the best status (installed > supported > unsupported)
                        if statusInt > bestStatus {
                            bestStatus = statusInt
                        }
                    }

                    macOSTranslationLanguageCache[language] = bestStatus
                }
            }
            hasCachedMacOSTranslationLanguages = true
            isCheckingLanguageAvailability = false

            #if DEBUG
            dprint("AppState: macOS Translation language availability cached")
            for (lang, status) in macOSTranslationLanguageCache.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
                dprint("  \(lang.displayName): \(status == 2 ? "installed" : status == 1 ? "needs download" : "unsupported")")
            }
            #endif
        }
        #else
        // Translation framework not available on older SDKs
        hasCachedMacOSTranslationLanguages = true
        #endif
    }

    /// Refresh macOS Translation language availability cache
    func refreshMacOSTranslationLanguageAvailability() {
        macOSTranslationLanguageCache.removeAll()
        hasCachedMacOSTranslationLanguages = false
        checkMacOSTranslationLanguageAvailability()
    }

    // MARK: - File Transcription

    /// Show notification alert for file transcription issues
    private func showFileTranscriptionNotice(_ message: String) {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("File Transcription", comment: "File transcription alert title")
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))

        // Configure alert to appear above floating panels
        // Presented as a sheet on the active window.

        WindowPresentation.alert(alert)
    }

    /// Transcribe an audio file
    /// - Parameter url: URL of the audio file to transcribe
    func transcribeAudioFile(_ url: URL) {
        // Check if provider supports file transcription
        guard selectedRealtimeProvider.supportsFileTranscription else {
            showFileTranscriptionNotice(FileTranscriptionError.providerNotSupported(selectedRealtimeProvider).localizedDescription)
            return
        }

        guard !isTranscriptionBusy else { return }
        cancelSelectionCopy()
        returnToOriginalText()

        // Cancel any existing file transcription task (defensive)
        fileTranscriptionTask?.cancel()
        fileTranscriptionTask = nil

        // Mutual exclusivity: close TTS panel if active
        if showTTSWindow || isSpeechActive {
            leaveSpeechPanel()
        }

        // Show STT panel if not already visible
        let isNewPanel = !showFloatingWindow
        if isNewPanel {
            currentTranscription = ""
            currentSessionTranscription = ""
            showFloatingWindowWithState()
        }

        // Start file transcription. The state changes at once, so that nothing else starts meanwhile.
        let draft = isNewPanel ? "" : (transcriptionPanelText.isEmpty ? currentTranscription : transcriptionPanelText)
        transcriptionState = .transcribingFile
        startedByFloatingMic = false
        fileTranscriptionTask = Task { @MainActor in
            guard !Task.isCancelled else { return }
            do {
                let result = try await FileTranscriptionService.shared.transcribe(
                    fileURL: url,
                    provider: selectedRealtimeProvider,
                    language: selectedSTTLanguage.isEmpty ? nil : selectedSTTLanguage
                )

                if !Task.isCancelled {
                    if let combined = FileTranscriptionText.appending(result.text, to: draft) {
                        currentTranscription = combined
                        transcriptionState = .result(combined)
                    } else {
                        transcriptionState = .error(NSLocalizedString("No speech could be recognized.", comment: "Empty file transcription"))
                    }
                }
            } catch {
                if !Task.isCancelled {
                    transcriptionState = .idle
                    showFileTranscriptionNotice(error.localizedDescription)
                }
            }
        }
    }

    /// Cancel ongoing file transcription
    func cancelFileTranscription() {
        fileTranscriptionTask?.cancel()
        fileTranscriptionTask = nil
        transcriptionState = .idle
    }


    /// Open file picker for audio file transcription
    func openAudioFileForTranscription() {
        // Check provider support first
        guard selectedRealtimeProvider.supportsFileTranscription else {
            showFileTranscriptionNotice(FileTranscriptionError.providerNotSupported(selectedRealtimeProvider).localizedDescription)
            return
        }

        let openPanel = NSOpenPanel()
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false
        openPanel.canChooseFiles = true

        openPanel.allowedContentTypes = AudioFileSupport.contentTypes(for: selectedRealtimeProvider)

        openPanel.title = NSLocalizedString("Select Audio File", comment: "Open panel title")
        openPanel.message = AudioFileSupport.formatHint(for: selectedRealtimeProvider) + "\n" + AudioFileSupport.limits(for: selectedRealtimeProvider)

        // Configure panel to appear above floating panels
        WindowLevelCoordinator.configureSavePanel(openPanel)

        // Bring app to front
        NSApp.activate(ignoringOtherApps: true)

        WindowPresentation.panel(openPanel) { [weak self] response in
            guard let self = self else { return }
            if response == .OK, let url = openPanel.url {
                self.transcribeAudioFile(url)
            }
        }
    }

    // MARK: - Preferences

    private func loadPreferences() {
        isLoadingPreferences = true
        defer { isLoadingPreferences = false }

        if let providerRaw = UserDefaults.standard.string(forKey: "selectedRealtimeProvider"),
           let provider = RealtimeSTTProvider(rawValue: providerRaw) {
            selectedRealtimeProvider = provider
        }

        if let sttModel = UserDefaults.standard.string(forKey: "selectedRealtimeSTTModel") {
            selectedRealtimeSTTModel = sttModel
        }

        if let ttsProviderRaw = UserDefaults.standard.string(forKey: "selectedTTSProvider"),
           let ttsProvider = TTSProvider(rawValue: ttsProviderRaw) {
            selectedTTSProvider = ttsProvider
        }

        if let ttsVoice = UserDefaults.standard.string(forKey: "selectedTTSVoice") {
            selectedTTSVoice = ttsVoice
        }

        if let ttsModel = UserDefaults.standard.string(forKey: "selectedTTSModel") {
            selectedTTSModel = ttsModel
        }

        if UserDefaults.standard.object(forKey: "selectedTTSSpeed") != nil {
            selectedTTSSpeed = UserDefaults.standard.double(forKey: "selectedTTSSpeed")
        }

        if let sttLanguage = UserDefaults.standard.string(forKey: "selectedSTTLanguage") {
            selectedSTTLanguage = sttLanguage
        }

        if let ttsLanguage = UserDefaults.standard.string(forKey: "selectedTTSLanguage") {
            selectedTTSLanguage = ttsLanguage
        }

        if let audioInputUID = UserDefaults.standard.string(forKey: "selectedAudioInputDeviceUID") {
            selectedAudioInputDeviceUID = audioInputUID
        }

        if let audioOutputUID = UserDefaults.standard.string(forKey: "selectedAudioOutputDeviceUID") {
            selectedAudioOutputDeviceUID = audioOutputUID
        }

        // Load audio source type, but reset App Audio to Microphone on startup
        // App Audio is session-only because the target app may not be running on next launch
        if let audioSourceTypeRaw = UserDefaults.standard.string(forKey: "selectedAudioInputSourceType"),
           let audioSourceType = AudioInputSourceType(rawValue: audioSourceTypeRaw) {
            // Reset App Audio to Microphone - App Audio is not persisted
            if audioSourceType == .applicationAudio {
                selectedAudioInputSourceType = .microphone
            } else {
                selectedAudioInputSourceType = audioSourceType
            }
        }

        // Note: selectedAudioAppBundleID is not loaded - it's session-only

        // VAD auto-stop settings
        if UserDefaults.standard.object(forKey: "vadMinimumRecordingTime") != nil {
            vadMinimumRecordingTime = UserDefaults.standard.double(forKey: "vadMinimumRecordingTime")
        }
        if UserDefaults.standard.object(forKey: "vadSilenceDuration") != nil {
            vadSilenceDuration = UserDefaults.standard.double(forKey: "vadSilenceDuration")
        }
        if UserDefaults.standard.object(forKey: "closePanelAfterPaste") != nil {
            closePanelAfterPaste = UserDefaults.standard.bool(forKey: "closePanelAfterPaste")
        }
        if UserDefaults.standard.object(forKey: "panelTextFontSize") != nil {
            panelTextFontSize = min(max(UserDefaults.standard.double(forKey: "panelTextFontSize"), Self.minPanelTextFontSize),
                                    Self.maxPanelTextFontSize)
        }

        // Auto-start settings
        if UserDefaults.standard.object(forKey: "sttAutoStart") != nil {
            sttAutoStart = UserDefaults.standard.bool(forKey: "sttAutoStart")
        }
        if UserDefaults.standard.object(forKey: "ttsAutoSpeak") != nil {
            ttsAutoSpeak = UserDefaults.standard.bool(forKey: "ttsAutoSpeak")
        }

        // Panel style
        if let panelStyleRaw = UserDefaults.standard.string(forKey: "panelStyle"),
           let style = PanelStyle(rawValue: panelStyleRaw) {
            panelStyle = style
        }

        // Subtitle mode settings
        if UserDefaults.standard.object(forKey: "subtitleModeEnabled") != nil {
            subtitleModeEnabled = UserDefaults.standard.bool(forKey: "subtitleModeEnabled")
        }
        if let subtitlePositionRaw = UserDefaults.standard.string(forKey: "subtitlePosition"),
           let position = SubtitlePosition(rawValue: subtitlePositionRaw) {
            subtitlePosition = position
        }
        if UserDefaults.standard.object(forKey: "subtitleFontSize") != nil {
            subtitleFontSize = UserDefaults.standard.double(forKey: "subtitleFontSize")
        }
        if UserDefaults.standard.object(forKey: "subtitleOpacity") != nil {
            subtitleOpacity = UserDefaults.standard.double(forKey: "subtitleOpacity")
        }
        if UserDefaults.standard.object(forKey: "subtitleBackgroundOpacity") != nil {
            subtitleBackgroundOpacity = UserDefaults.standard.double(forKey: "subtitleBackgroundOpacity")
        }
        if UserDefaults.standard.object(forKey: "subtitleMaxLines") != nil {
            subtitleMaxLines = UserDefaults.standard.integer(forKey: "subtitleMaxLines")
        }
        if UserDefaults.standard.object(forKey: "subtitleHidePanelWhenActive") != nil {
            subtitleHidePanelWhenActive = UserDefaults.standard.bool(forKey: "subtitleHidePanelWhenActive")
        }
        if UserDefaults.standard.object(forKey: "subtitleUseCustomPosition") != nil {
            subtitleUseCustomPosition = UserDefaults.standard.bool(forKey: "subtitleUseCustomPosition")
        }
        if UserDefaults.standard.object(forKey: "subtitleCustomX") != nil {
            subtitleCustomX = UserDefaults.standard.double(forKey: "subtitleCustomX")
        }
        if UserDefaults.standard.object(forKey: "subtitleCustomY") != nil {
            subtitleCustomY = UserDefaults.standard.double(forKey: "subtitleCustomY")
        }

        // Subtitle translation settings
        if UserDefaults.standard.object(forKey: "subtitleTranslationEnabled") != nil {
            subtitleTranslationEnabled = UserDefaults.standard.bool(forKey: "subtitleTranslationEnabled")
        }
        if UserDefaults.standard.object(forKey: "subtitleShowOriginal") != nil {
            subtitleShowOriginal = UserDefaults.standard.bool(forKey: "subtitleShowOriginal")
        }

        // Translation settings
        if let translationProviderRaw = UserDefaults.standard.string(forKey: "translationProvider"),
           let provider = TranslationProvider(rawValue: translationProviderRaw) {
            translationProvider = provider
        }
        selectedTranslationModel = UserDefaults.standard.string(forKey: "selectedTranslationModel") ?? ""
        if let translationTargetRaw = UserDefaults.standard.string(forKey: "translationTargetLanguage"),
           let language = LanguageCode(rawValue: translationTargetRaw) {
            translationTargetLanguage = language
        }

        // Donation reminder settings
        if let savedDate = UserDefaults.standard.object(forKey: "firstLaunchDate") as? Date {
            firstLaunchDate = savedDate
        }
        if UserDefaults.standard.object(forKey: "donationReminderCount") != nil {
            donationReminderCount = UserDefaults.standard.integer(forKey: "donationReminderCount")
        }
        if UserDefaults.standard.object(forKey: "donationDismissedPermanently") != nil {
            donationDismissedPermanently = UserDefaults.standard.bool(forKey: "donationDismissedPermanently")
        }
        if let savedNextDate = UserDefaults.standard.object(forKey: "nextDonationReminderDate") as? Date {
            nextDonationReminderDate = savedNextDate
        }

        // Validate providers: fall back to macOS if selected provider requires API key but it's not available
        validateSelectedProviders()
        let stt = RealtimeSTTFactory.makeService(for: selectedRealtimeProvider)
        selectedRealtimeSTTModel = ModelSelection.resolve(selectedRealtimeSTTModel,
            availableIDs: stt.availableModels().map(\.id), defaultID: stt.defaultModelId)
        let tts = TTSFactory.makeService(for: selectedTTSProvider)
        selectedTTSModel = ModelSelection.resolve(selectedTTSModel,
            availableIDs: tts.availableModels().map(\.id), defaultID: tts.defaultModelId)
        selectedTranslationModel = ModelSelection.resolve(selectedTranslationModel,
            availableIDs: translationProvider.availableModels.map(\.id), defaultID: translationProvider.defaultModelId)

    }

    /// Validate that selected providers are available (have API keys if required)
    private func validateSelectedProviders() {
        // Validate STT provider
        if selectedRealtimeProvider.requiresAPIKey && !hasAPIKeyForSTT(selectedRealtimeProvider) {
            selectedRealtimeProvider = .macOS
        }

        // macOS STT doesn't support Auto — ensure a language is explicitly set
        if selectedRealtimeProvider == .macOS && selectedSTTLanguage.isEmpty {
            selectedSTTLanguage = LanguageCode.defaultLanguage(for: .macOS).rawValue
        }

        // Validate TTS provider
        if selectedTTSProvider.requiresAPIKey && !hasAPIKeyForTTS(selectedTTSProvider) {
            selectedTTSProvider = .macOS
        }
    }

    /// After a key was removed: a service left without one gives way to macOS, once it is not in use.
    func leaveServicesWithoutKey() {
        func isRemoved(_ name: String?) -> Bool { name.map { apiKeyManager.keyStatus(for: $0) == .notSet } ?? false }
        let leavesTranscription = isRemoved(selectedRealtimeProvider.envKeyName)
        let leavesSpeech = isRemoved(selectedTTSProvider.envKeyName)
        hasServiceToLeave = (leavesTranscription && isTranscriptionBusy) || (leavesSpeech && isSpeechActive)
        if leavesTranscription, !isTranscriptionBusy { selectedRealtimeProvider = .macOS }
        if leavesSpeech, !isSpeechActive { selectedTTSProvider = .macOS }
    }

    private func hasAPIKeyForSTT(_ provider: RealtimeSTTProvider) -> Bool {
        switch provider {
        case .openAI:
            return apiKeyManager.hasAPIKey(for: .openAI)
        case .gemini:
            return apiKeyManager.hasAPIKey(for: .gemini)
        case .elevenLabs:
            return apiKeyManager.hasAPIKey(for: .elevenLabs)
        case .grok:
            return apiKeyManager.hasAPIKey(for: .grok)
        case .macOS:
            return true
        }
    }

    private func hasAPIKeyForTTS(_ provider: TTSProvider) -> Bool {
        switch provider {
        case .openAI:
            return apiKeyManager.hasAPIKey(for: .openAI)
        case .gemini:
            return apiKeyManager.hasAPIKey(for: .gemini)
        case .elevenLabs:
            return apiKeyManager.hasAPIKey(for: .elevenLabs)
        case .grok:
            return apiKeyManager.hasAPIKey(for: .grok)
        case .macOS:
            return true
        }
    }

    private func savePreferences() {
        guard persistsPreferences else { return }
        // Debounce: coalesce rapid didSet calls into a single UserDefaults write
        savePreferencesWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.savePreferencesNow()
        }
        savePreferencesWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: workItem)
    }

    /// Flush a pending debounced preference save (called on app termination)
    private func flushPendingPreferencesSave() {
        savePreferencesWorkItem?.cancel()
        savePreferencesWorkItem = nil
        savePreferencesNow()
    }

    private func savePreferencesNow() {
        UserDefaults.standard.set(selectedRealtimeProvider.rawValue, forKey: "selectedRealtimeProvider")
        UserDefaults.standard.set(selectedRealtimeSTTModel, forKey: "selectedRealtimeSTTModel")
        UserDefaults.standard.set(selectedTTSProvider.rawValue, forKey: "selectedTTSProvider")
        UserDefaults.standard.set(selectedTTSVoice, forKey: "selectedTTSVoice")
        UserDefaults.standard.set(selectedTTSModel, forKey: "selectedTTSModel")
        UserDefaults.standard.set(selectedTTSSpeed, forKey: "selectedTTSSpeed")
        UserDefaults.standard.set(selectedSTTLanguage, forKey: "selectedSTTLanguage")
        UserDefaults.standard.set(selectedTTSLanguage, forKey: "selectedTTSLanguage")
        UserDefaults.standard.set(selectedAudioInputDeviceUID, forKey: "selectedAudioInputDeviceUID")
        UserDefaults.standard.set(selectedAudioOutputDeviceUID, forKey: "selectedAudioOutputDeviceUID")

        // Save audio source type, but don't persist App Audio (save as Microphone instead)
        // App Audio is session-only because the target app may not be running on next launch
        let sourceTypeToSave: AudioInputSourceType = selectedAudioInputSourceType == .applicationAudio
            ? .microphone
            : selectedAudioInputSourceType
        UserDefaults.standard.set(sourceTypeToSave.rawValue, forKey: "selectedAudioInputSourceType")

        // VAD auto-stop settings
        UserDefaults.standard.set(vadMinimumRecordingTime, forKey: "vadMinimumRecordingTime")
        UserDefaults.standard.set(vadSilenceDuration, forKey: "vadSilenceDuration")

        // STT panel behavior
        UserDefaults.standard.set(closePanelAfterPaste, forKey: "closePanelAfterPaste")

        // Panel text appearance
        UserDefaults.standard.set(panelTextFontSize, forKey: "panelTextFontSize")

        // Auto-start settings
        UserDefaults.standard.set(sttAutoStart, forKey: "sttAutoStart")
        UserDefaults.standard.set(ttsAutoSpeak, forKey: "ttsAutoSpeak")

        // Panel style
        UserDefaults.standard.set(panelStyle.rawValue, forKey: "panelStyle")

        // Subtitle mode settings
        UserDefaults.standard.set(subtitleModeEnabled, forKey: "subtitleModeEnabled")
        UserDefaults.standard.set(subtitlePosition.rawValue, forKey: "subtitlePosition")
        UserDefaults.standard.set(subtitleFontSize, forKey: "subtitleFontSize")
        UserDefaults.standard.set(subtitleOpacity, forKey: "subtitleOpacity")
        UserDefaults.standard.set(subtitleBackgroundOpacity, forKey: "subtitleBackgroundOpacity")
        UserDefaults.standard.set(subtitleMaxLines, forKey: "subtitleMaxLines")
        UserDefaults.standard.set(subtitleHidePanelWhenActive, forKey: "subtitleHidePanelWhenActive")
        UserDefaults.standard.set(subtitleUseCustomPosition, forKey: "subtitleUseCustomPosition")
        UserDefaults.standard.set(subtitleCustomX, forKey: "subtitleCustomX")
        UserDefaults.standard.set(subtitleCustomY, forKey: "subtitleCustomY")

        // Subtitle translation settings
        UserDefaults.standard.set(subtitleTranslationEnabled, forKey: "subtitleTranslationEnabled")
        UserDefaults.standard.set(subtitleShowOriginal, forKey: "subtitleShowOriginal")

        // Translation settings
        UserDefaults.standard.set(translationProvider.rawValue, forKey: "translationProvider")
        UserDefaults.standard.set(selectedTranslationModel, forKey: "selectedTranslationModel")
        UserDefaults.standard.set(translationTargetLanguage.rawValue, forKey: "translationTargetLanguage")

        // Note: selectedAudioAppBundleID is not saved - it's session-only
    }

    // MARK: - Donation Reminder

    /// Check if the donation reminder should be shown
    func shouldShowDonationReminder() -> Bool {
        // Already dismissed permanently
        guard !donationDismissedPermanently else { return false }

        guard let firstLaunch = firstLaunchDate else { return false }

        let now = Date()

        if let nextDate = nextDonationReminderDate {
            // Subsequent reminders: after nextDonationReminderDate
            return now >= nextDate
        } else {
            // First reminder: 30 days after first launch
            let daysSinceFirstLaunch = Calendar.current.dateComponents([.day], from: firstLaunch, to: now).day ?? 0
            return daysSinceFirstLaunch >= 30
        }
    }

    /// Show the donation reminder dialog
    func showDonationReminder() {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("Thank you for using SpeechDock", comment: "Donation reminder title")
        alert.informativeText = NSLocalizedString("This app is free and open source. Development and maintenance costs (Apple Developer Program, etc.) are covered by the developer. If SpeechDock has been helpful to you, please consider supporting its continued development.", comment: "Donation reminder message")
        alert.alertStyle = .informational
        alert.icon = NSApp.applicationIconImage

        // Buttons are added in order: first = rightmost (default)
        alert.addButton(withTitle: NSLocalizedString("Support", comment: "Donation reminder button"))
        alert.addButton(withTitle: NSLocalizedString("Already Supported", comment: "Donation reminder button"))
        alert.addButton(withTitle: NSLocalizedString("Later", comment: "Donation reminder button"))

        // Presented as a sheet on the active window.

        WindowPresentation.alert(alert) { [self] response in
        switch response {
        case .alertFirstButtonReturn:
            // Support → Open GitHub Sponsors
            if let url = URL(string: "https://github.com/sponsors/yohasebe") {
                NSWorkspace.shared.open(url)
            }
            donationDismissedPermanently = true
        case .alertSecondButtonReturn:
            // Already Supported → Never show again
            donationDismissedPermanently = true
        case .alertThirdButtonReturn:
            // Later → Show again in 30 days
            donationReminderCount += 1
            nextDonationReminderDate = Calendar.current.date(byAdding: .day, value: 30, to: Date())
        default:
            break
        }
        }
    }
}

// MARK: - HotKeyServiceDelegate

extension AppState: HotKeyServiceDelegate {
    nonisolated func hotKeyPressed() {
        Task { @MainActor in
            CommandPaletteManager.shared.close()
            self.toggleRecording()
        }
    }

    nonisolated func ttsHotKeyPressed() {
        // Capture frontmost app IMMEDIATELY before any async scheduling
        let frontmostApp = NSWorkspace.shared.frontmostApplication

        Task { @MainActor in
            CommandPaletteManager.shared.close()
            self.speakSelection(from: frontmostApp)
        }
    }

    /// Speaks the text selected in an app, or stops while something is spoken.
    /// The text is copied before the speech panel opens and takes the focus.
    @MainActor func speakSelection(from app: NSRunningApplication?) {
        let previousCopy = selectionCopyTask
        previousCopy?.cancel()
        guard !isSpeechActive else { return stopTTS() }
        // Copying now would mix with the clipboard the floating mic pastes from.
        // Starting speech would drop a transcription.
        guard !isFloatingMicBusy, !isTranscriptionBusy, canSpeakPanelText else { return NSSound.beep() }
        if let app, app.processIdentifier == getpid() {
            return speakPanelSelection(panelSelection())
        }
        // Nothing can be read from an app the user has not allowed
        guard let app, AppControlAccess.allows(app) else {
            startTTS(with: nil)
            if let app { AppControlAccess.request(for: app) }
            return
        }

        selectionCopyTask = Task {
            // Until the copy before this one is put back, the clipboard is not the user's
            await previousCopy?.value
            guard !Task.isCancelled else { return }
            let selection = await TextSelectionService.shared.selection(in: app)
            // What the user started meanwhile goes on
            guard !Task.isCancelled, !isSpeechActive, !ocrCoordinator.isSelecting, !isTranscriptionBusy else { return }
            switch selection {
            case .text(let text): startTTS(with: text)
            case .none: startTTS(with: nil)
            case .otherAppInFront: NSSound.beep()
            }
        }
    }

    /// Speaks text selected in one of SpeechDock's own panels. The speech panel keeps its whole text.
    private func speakPanelSelection(_ text: String?) {
        if showTTSWindow, let text { speak(text) } else { startTTS(with: text) }
    }

    /// Gives up a selection still being copied, for a transcription that starts now.
    @MainActor func cancelSelectionCopy() { selectionCopyTask?.cancel() }

    nonisolated func ocrHotKeyPressed() {
        Task { @MainActor in
            CommandPaletteManager.shared.close()
            self.startOCR()
        }
    }

    nonisolated func subtitleHotKeyPressed() {
        Task { @MainActor in
            CommandPaletteManager.shared.close()
            self.toggleSubtitleMode()
        }
    }

    nonisolated func commandPaletteHotKeyPressed() {
        Task { @MainActor in
            self.toggleCommandPalette()
        }
    }

    nonisolated func quickTranscriptionHotKeyPressed() {
        Task { @MainActor in
            CommandPaletteManager.shared.close()
            self.toggleQuickTranscription()
        }
    }
}

// MARK: - RealtimeSTTDelegate

extension AppState: RealtimeSTTDelegate {
    /// Whether a result from `service` may update the transcription: only the
    /// session started last, even after it has been stopped
    private func acceptsResult(from service: RealtimeSTTService) -> Bool {
        resultSourceSTTService === service
    }

    func realtimeSTT(_ service: RealtimeSTTService, didReceivePartialResult text: String) {
        guard acceptsResult(from: service) else { return }
        // Update current transcription (View handles accumulation)
        currentTranscription = text
        // Store session transcription for subtitle display (current session only)
        currentSessionTranscription = text
        // Keep in recording state while receiving partial results

        // Process subtitle translation if enabled
        if subtitleModeEnabled && subtitleTranslationEnabled {
            Task {
                await SubtitleTranslationService.shared.processTextUpdate(text, isFinal: false, appState: self)
            }
        }
    }

    func realtimeSTT(_ service: RealtimeSTTService, didReceiveFinalResult text: String) {
        guard acceptsResult(from: service) else { return }
        // Update current transcription (View handles accumulation)
        currentTranscription = text
        // Store session transcription for subtitle display (current session only)
        currentSessionTranscription = text

        // Process subtitle translation if enabled (mark as final for immediate translation)
        if subtitleModeEnabled && subtitleTranslationEnabled {
            Task {
                await SubtitleTranslationService.shared.processTextUpdate(text, isFinal: true, appState: self)
            }
        }

        // For "record then transcribe" providers, update state when result arrives
        if transcriptionState == .processing {
            if !text.isEmpty {
                transcriptionState = .result(text)
            } else {
                transcriptionState = .idle
            }
            // Clean up the service
            realtimeSTTService = nil
        }
    }

    func realtimeSTT(_ service: RealtimeSTTService, didFailWithError error: Error) {
        // Only the current session's failure ends the recording; a session that
        // has already been stopped or replaced must not tear down a newer one
        guard realtimeSTTService === service else { return }

        // Tear down the recording session exactly as stopRecording() does.
        // Without this, a mid-recording STT failure leaves `isRecording` true
        // (menu bar stuck on "Recording"), the duration timer firing every
        // 0.1s, and system audio capture running, even though the STT service
        // below is discarded.
        recordingStartTask?.cancel()
        recordingStartTask = nil
        recordingPreparationMessage = nil
        isRecording = false
        stopDurationTimer()

        // Preserve accumulated text if any — save to history and keep in panel
        let text = currentTranscription.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            saveToHistory(text)
            // Keep text visible in panel via .result state instead of .error
            transcriptionState = .result(text)
        } else {
            transcriptionState = .error(error.localizedDescription)
        }

        realtimeSTTService = nil
        // A service that gave up reconnecting still has the microphone open. Its text is kept above.
        if service.isListening {
            service.delegate = nil
            service.stopListening()
        }

        // Stop system audio capture if active
        if systemAudioCaptureService.isCapturing {
            Task {
                await systemAudioCaptureService.stopCapturing()
            }
        }

        // Hide subtitle overlay and restore panel (deferred to avoid blocking)
        let shouldRestorePanel = subtitleHidePanelWhenActive && showFloatingWindow
        Task { @MainActor in
            SubtitleOverlayManager.shared.hide()
            if shouldRestorePanel {
                // Small delay to let UI settle before bringing panel back
                try? await Task.sleep(nanoseconds: 50_000_000)  // 50ms
                floatingWindowManager.bringToFront()
            }
        }
    }

    func realtimeSTT(_ service: RealtimeSTTService, didUpdatePreparation message: String?) {
        guard realtimeSTTService === service else { return }
        recordingPreparationMessage = message
    }

    func realtimeSTT(_ service: RealtimeSTTService, didChangeListeningState isListening: Bool) {
        // State is managed by start/stop methods
    }
}

// MARK: - TTSDelegate

extension AppState: TTSDelegate {
    func tts(_ service: TTSService, willSpeakRange range: NSRange, of text: String) {
        guard ttsService === service else { return }
        // Word highlighting removed - streaming mode doesn't provide timing info
    }

    func ttsDidStartSpeaking(_ service: TTSService) {
        guard ttsService === service else { return }
        ttsState = .speaking
    }

    func tts(_ service: TTSService, didFinishSpeaking successfully: Bool) {
        guard ttsService === service else { return }
        ttsState = .idle
        // Without the panel there is nothing to play or save it for again
        if !showTTSWindow { service.clearAudioCache() }
    }

    func tts(_ service: TTSService, didFailWithError error: Error) {
        guard ttsService === service else { return }
        ttsState = .error(error.localizedDescription)
    }
}

// MARK: - SystemAudioCaptureDelegate

extension AppState: SystemAudioCaptureDelegate {
    func systemAudioCapture(_ capture: SystemAudioCaptureService, didCaptureAudioBuffer buffer: AVAudioPCMBuffer) {
        // Forward audio buffer to STT service
        realtimeSTTService?.processAudioBuffer(buffer)
    }

    func systemAudioCapture(_ capture: SystemAudioCaptureService, didFailWithError error: Error) {
        stopRecording()
        transcriptionState = .error(error.localizedDescription)
    }
}
