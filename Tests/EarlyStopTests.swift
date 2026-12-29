import AVFoundation
import XCTest
@testable import SpeechDock

/// Stopping after the user was told to speak, before the service is ready.
@MainActor
final class EarlyStopTests: XCTestCase {
    private final class SlowSTT: RealtimeSTTService {
        weak var delegate: RealtimeSTTDelegate?
        var isListening = false
        var selectedModel = "test"
        var selectedLanguage = ""
        var audioInputDeviceUID = ""
        var audioSource: STTAudioSource = .microphone
        var vadMinimumRecordingTime: TimeInterval = 0
        var vadSilenceDuration: TimeInterval = 0
        var isInputStopped = false
        var ready: CheckedContinuation<Void, Never>?

        func startListening() async throws {
            isListening = true
            AudioLevelMonitor.shared.start(for: self)
            AudioLevelMonitor.shared.updateLevel(from: [0.1, -0.1])
            await withCheckedContinuation { ready = $0 }
        }
        func stopInput() { isInputStopped = true }
        func stopListening() {
            isListening = false
            AudioLevelMonitor.shared.stop(for: self)
        }
        func finishListening() async {
            delegate?.realtimeSTT(self, didReceiveFinalResult: "Spoken early")
            stopListening()
        }
        func availableModels() -> [RealtimeSTTModelInfo] { [] }
        func processAudioBuffer(_ buffer: AVAudioPCMBuffer) {}
    }

    private func wait(until condition: () -> Bool) async {
        for _ in 0..<100 where !condition() { try? await Task.sleep(for: .milliseconds(20)) }
    }

    override func setUp() async throws {
        try XCTSkipUnless(AVCaptureDevice.authorizationStatus(for: .audio) == .authorized,
                          "Starting a recording needs microphone access")
    }

    func testThePanelKeepsWhatWasSaid() async {
        let state = AppState(startServices: false)
        let service = SlowSTT()
        state.sttServiceFactory = { _ in service }
        defer { state.cancelRecording() }
        state.startRecording()
        await wait { state.isHearing && service.ready != nil }
        XCTAssertTrue(state.invitesSpeech)

        state.stopActiveRecording()
        XCTAssertTrue(service.isInputStopped)
        state.stopActiveRecording()
        XCTAssertTrue(state.isPanelRecording, "waits for the service, also when stopped twice")
        service.ready?.resume()
        await wait { !state.isTranscriptionBusy }
        XCTAssertEqual(state.transcriptionState, .result("Spoken early"))
        XCTAssertEqual(PanelTextViewHolder.shared.textView?.string, "Spoken early")
    }

    func testTheFloatingMicPastesWhatWasSaid() async {
        let manager = FloatingMicButtonManager.shared
        let state = AppState(startServices: false)
        let service = SlowSTT()
        state.sttServiceFactory = { _ in service }
        if manager.isVisible { manager.hide() }
        manager.show(appState: state)
        let inserter = manager.insertText
        var inserted: [String] = []
        manager.insertText = { inserted.append($0) }
        defer {
            manager.insertText = inserter
            manager.hide()
        }
        manager.startRecording()
        await wait { state.isHearing && service.ready != nil }

        manager.stopRecording()
        XCTAssertTrue(service.isInputStopped)
        XCTAssertTrue(state.isFloatingMicBusy)
        service.ready?.resume()
        await wait { !state.isTranscriptionBusy }
        XCTAssertEqual(inserted, ["Spoken early"])
        XCTAssertEqual(state.transcriptionState, .idle)
    }
}
