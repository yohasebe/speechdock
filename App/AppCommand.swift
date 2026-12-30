import AppKit
import HotKey
import SwiftUI

/// Something the user can ask for from the menu or the command palette: its
/// name, look and availability in the app's current state, and what it does.
struct AppCommand: Identifiable {
    enum ID: Hashable {
        case transcription, floatingMicRecording, stopRecording
        case audioFile, history
        case speakSelection, stopSpeaking, pauseSpeaking, resumeSpeaking, speakScreen
        case subtitles, settings
    }

    let id: ID
    let title: String
    let symbol: String
    let tile: Color
    var keys: KeyCombo?
    var isOn = false
    var isEnabled = true
    var action: @MainActor () -> Void = {}
}

@MainActor
extension AppCommand {
    /// The recording made in the transcription panel, or its stop while it runs.
    static func panelRecording(_ state: AppState) -> AppCommand {
        let keys = state.hotKeyService?.sttKeyCombo
        if state.isPanelRecording { return stopRecording(state, keys: keys) }
        return AppCommand(id: .transcription, title: NSLocalizedString("Transcription", comment: "Menu item"),
                          symbol: "mic.fill", tile: Palette.recording, keys: keys,
                          isEnabled: !state.isTranscriptionBusy) { state.toggleRecording() }
    }

    /// The recording made with the floating mic, or its stop while it runs.
    static func floatingMicRecording(_ state: AppState) -> AppCommand {
        let keys = state.hotKeyService?.quickTranscriptionKeyCombo
        if state.isQuickRecording { return stopRecording(state, keys: keys) }
        return AppCommand(id: .floatingMicRecording, title: NSLocalizedString("Record with Floating Mic", comment: "Menu item"),
                          symbol: "mic.badge.plus", tile: Palette.recording, keys: keys,
                          isEnabled: !state.isTranscriptionBusy) { state.toggleQuickTranscription() }
    }

    private static func stopRecording(_ state: AppState, keys: KeyCombo?) -> AppCommand {
        AppCommand(id: .stopRecording, title: NSLocalizedString("Stop Recording", comment: "Menu item"),
                   symbol: "stop.fill", tile: Palette.recording, keys: keys) { state.stopActiveRecording() }
    }

    static func audioFile(_ state: AppState) -> AppCommand {
        AppCommand(id: .audioFile, title: NSLocalizedString("Transcribe Audio File...", comment: "Menu item"),
                   symbol: "waveform", tile: Palette.recording,
                   isEnabled: state.selectedRealtimeProvider.supportsFileTranscription && !state.isTranscriptionBusy) {
            state.openAudioFileForTranscription()
        }
    }

    /// Leads to the past transcriptions; the menu and the palette list them in their own way.
    static func history(_ state: AppState, isEmpty: Bool) -> AppCommand {
        AppCommand(id: .history, title: NSLocalizedString("Transcription History", comment: "Menu item"),
                   symbol: "clock", tile: Palette.recording,
                   isEnabled: !state.isTranscriptionBusy && !isEmpty)
    }

    /// Speaks the selection, or stops while something is spoken.
    /// Speech waits for a transcription, because starting it would drop the recording.
    static func speech(_ state: AppState, from app: NSRunningApplication? = nil) -> AppCommand {
        let keys = state.hotKeyService?.ttsKeyCombo
        if state.isSpeechActive {
            return AppCommand(id: .stopSpeaking, title: NSLocalizedString("Stop Speaking", comment: "Menu item"),
                              symbol: "stop.fill", tile: Palette.accent, keys: keys) { state.stopTTS() }
        }
        return AppCommand(id: .speakSelection, title: NSLocalizedString("Speak Selected Text", comment: "Menu item"),
                          symbol: "speaker.wave.2.fill", tile: Palette.accent, keys: keys,
                          isEnabled: !state.isTranscriptionBusy && state.canSpeakPanelText) {
            state.speakSelection(from: app ?? NSWorkspace.shared.frontmostApplication)
        }
    }

    /// Pauses or resumes the speech, or nil when nothing is playing.
    static func pause(_ state: AppState) -> AppCommand? {
        switch state.ttsState {
        case .speaking:
            return AppCommand(id: .pauseSpeaking, title: NSLocalizedString("Pause", comment: "Command"),
                              symbol: "pause.fill", tile: Palette.accent) { state.pauseResumeTTS() }
        case .paused:
            return AppCommand(id: .resumeSpeaking, title: NSLocalizedString("Resume", comment: "Command"),
                              symbol: "play.fill", tile: Palette.accent,
                              isEnabled: state.canSpeakPanelText) { state.pauseResumeTTS() }
        case .idle, .loading, .error:
            return nil
        }
    }

    static func speakScreen(_ state: AppState) -> AppCommand {
        AppCommand(id: .speakScreen, title: NSLocalizedString("Speak Text on Screen...", comment: "Menu item"),
                   symbol: "text.viewfinder", tile: Palette.accent, keys: state.hotKeyService?.ocrKeyCombo,
                   isEnabled: !state.isTranscriptionBusy && !state.ocrCoordinator.isSelecting && !state.ocrCoordinator.isProcessing) {
            state.startOCR()
        }
    }

    static func subtitles(_ state: AppState) -> AppCommand {
        AppCommand(id: .subtitles, title: NSLocalizedString("Subtitles", comment: "Menu item"),
                   symbol: "captions.bubble.fill", tile: Palette.violet, keys: state.hotKeyService?.subtitleKeyCombo,
                   isOn: state.subtitleModeEnabled) { state.toggleSubtitleMode() }
    }

    static func settings() -> AppCommand {
        AppCommand(id: .settings, title: NSLocalizedString("Settings...", comment: "Menu item"),
                   symbol: "gearshape.fill", tile: Palette.slate) { WindowManager.shared.openSettingsWindow() }
    }
}
