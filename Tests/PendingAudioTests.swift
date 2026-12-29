import XCTest
@testable import SpeechDock

@MainActor
final class PendingAudioTests: XCTestCase {
    private func byte(_ value: UInt8) -> Data { Data([value]) }

    func testAudioThatComesInWhileSendingFollowsWhatWasKept() async {
        let audio = PendingAudio(limit: 100)
        audio.hold()
        for value in 1...3 { XCTAssertTrue(audio.keep(byte(UInt8(value)))) }
        var sent: [UInt8] = []
        await audio.send { data in
            sent.append(data[0])
            if data[0] == 1 { XCTAssertTrue(audio.keep(self.byte(4))) }
        }
        XCTAssertEqual(sent, [1, 2, 3, 4])
        XCTAssertFalse(audio.keep(byte(5)), "sent directly from now on")
    }

    func testTheOldestAudioIsDroppedBeyondTheLimit() async {
        let audio = PendingAudio(limit: 2)
        audio.hold()
        for value in 1...4 { _ = audio.keep(byte(UInt8(value))) }
        var sent: [UInt8] = []
        await audio.send { sent.append($0[0]) }
        XCTAssertEqual(sent, [3, 4])
    }

    func testNothingIsSentAfterClearing() async {
        let audio = PendingAudio(limit: 100)
        audio.hold()
        for value in 1...3 { _ = audio.keep(byte(UInt8(value))) }
        var sent: [UInt8] = []
        await audio.send { data in
            sent.append(data[0])
            audio.clear()
            audio.hold()
            _ = audio.keep(self.byte(9))
        }
        XCTAssertEqual(sent, [1])
        XCTAssertTrue(audio.keep(byte(10)), "the new recording still waits for its connection")
    }

    func testAudioLeftWhenTheConnectionIsLostIsSentOnTheNextOne() async {
        let audio = PendingAudio(limit: 100)
        audio.hold()
        for value in 1...3 { _ = audio.keep(byte(UInt8(value))) }
        var sent: [UInt8] = []
        await audio.send { data in
            sent.append(data[0])
            audio.hold()
        }
        XCTAssertEqual(sent, [1])
        XCTAssertTrue(audio.keep(byte(4)))
        var isDone = false
        let waiting = Task { await audio.waitUntilSent(); isDone = true }
        try? await Task.sleep(for: .milliseconds(60))
        XCTAssertFalse(isDone, "stopping waits for the audio that is left")
        await audio.send { sent.append($0[0]) }
        await waiting.value
        XCTAssertEqual(sent, [1, 2, 3, 4])
    }

    func testARecordingThatEndsLateDoesNotStopTheNextOne() {
        let monitor = AudioLevelMonitor.shared
        let old = NSObject(), new = NSObject()
        monitor.start(for: old)
        monitor.start(for: new)
        monitor.stop(for: old)
        XCTAssertTrue(monitor.isActive)
        monitor.stop(for: new)
        XCTAssertFalse(monitor.isActive)
    }

    func testTheUserIsInvitedToSpeakOnceSoundArrives() async throws {
        let state = AppState(startServices: false)
        let monitor = AudioLevelMonitor.shared
        defer { monitor.stop(for: self) }
        state.transcriptionState = .preparing
        monitor.start(for: self)
        monitor.updateLevel(from: [0, 0, 0])
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(state.isHearing, "a device that was just opened sends silence")
        monitor.updateLevel(from: [0, 0.01, 0])
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(state.isHearing)
        XCTAssertTrue(state.invitesSpeech)
        state.recordingPreparationMessage = "Downloading"
        XCTAssertFalse(state.invitesSpeech)
        state.recordingPreparationMessage = nil
        state.currentTranscription = "earlier text"
        XCTAssertTrue(state.invitesSpeech, "text from before this recording")
        state.startedByFloatingMic = true
        XCTAssertFalse(state.invitesSpeech)
        state.transcriptionState = .idle
        XCTAssertFalse(state.isHearing)
    }
}
