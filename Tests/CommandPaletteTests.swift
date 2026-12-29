import AppKit
import XCTest
@testable import SpeechDock

@MainActor
final class CommandPaletteTests: XCTestCase {
    private let entries = (1...12).map { TranscriptionHistoryEntry(id: UUID(), date: Date(), provider: "macOS", text: "Entry \($0)", wordCount: 2) }

    private func ids(_ state: AppState) -> [AppCommand.ID] {
        CommandPalette.sections(for: state, hasHistory: true).joined().map(\.id)
    }

    private func isEnabled(_ id: AppCommand.ID, _ state: AppState) -> Bool? {
        CommandPalette.sections(for: state, hasHistory: true).joined().first { $0.id == id }?.command.isEnabled
    }

    func testEveryKeyIsUsedOnce() {
        let state = AppState(startServices: false)
        for speech in [TTSState.idle, .loading, .speaking, .paused] {
            state.ttsState = speech
            let keys = CommandPalette.sections(for: state, hasHistory: true).joined().map(\.key)
            XCTAssertEqual(Set(keys).count, keys.count)
        }
    }

    func testAKeyChoosesItsCommand() {
        let state = AppState(startServices: false)
        let palette = CommandPalette(state: state, entries: entries)
        guard case .run(.floatingMicRecording) = palette.handle(.character("m")) else { return XCTFail("M") }
        XCTAssertEqual(palette.selection, CommandPalette.Row.command(.floatingMicRecording))
        guard case .run(.settings) = palette.handle(.character(",")) else { return XCTFail(",") }
        XCTAssertNil(palette.handle(.character("x")))
        XCTAssertNil(palette.handle(.character("ß")))
    }

    func testArrowsAndReturn() {
        let state = AppState(startServices: false)
        let palette = CommandPalette(state: state, entries: entries)
        XCTAssertEqual(palette.selection, CommandPalette.Row.command(.transcription))
        XCTAssertNil(palette.handle(.up))
        XCTAssertEqual(palette.selection, CommandPalette.Row.command(.settings))
        XCTAssertNil(palette.handle(.down))
        XCTAssertNil(palette.handle(.down))
        guard case .run(.floatingMicRecording) = palette.handle(.confirm) else { return XCTFail("Return") }
    }

    func testStopComesFirstWhileRecording() {
        let state = AppState(startServices: false)
        state.isRecording = true
        for floatingMic in [false, true] {
            state.startedByFloatingMic = floatingMic
            let first = CommandPalette.sections(for: state, hasHistory: true).first?.first
            XCTAssertEqual(first?.id, .stopRecording)
            XCTAssertEqual(first?.key, floatingMic ? "M" : "R")
            XCTAssertEqual(isEnabled(floatingMic ? .transcription : .floatingMicRecording, state), false)
            XCTAssertEqual(isEnabled(.speakSelection, state), false)
            XCTAssertEqual(isEnabled(.speakScreen, state), false)
            XCTAssertEqual(CommandPalette(state: state, entries: entries).selection, CommandPalette.Row.command(.stopRecording))
        }
    }

    func testStopAndPauseComeFirstWhileSpeaking() {
        let state = AppState(startServices: false)
        state.ttsState = .speaking
        XCTAssertEqual(Array(ids(state).prefix(2)), [.stopSpeaking, .pauseSpeaking])
        state.ttsState = .paused
        XCTAssertEqual(Array(ids(state).prefix(2)), [.stopSpeaking, .resumeSpeaking])
        state.ttsState = .loading
        XCTAssertEqual(Array(ids(state).prefix(2)), [.stopSpeaking, .transcription])
    }

    func testAKeyToStopDoesNotStartWhatHasJustEnded() {
        let state = AppState(startServices: false)
        state.isRecording = true
        let palette = CommandPalette(state: state, entries: entries)
        state.isRecording = false
        XCTAssertNil(palette.handle(.confirm))
        XCTAssertNil(palette.handle(.character("r")))
        XCTAssertFalse(CommandPalette.run(.stopRecording, in: state))
        // Pressed again, it does what the palette shows now.
        guard case .run(.transcription) = palette.handle(.character("r")) else { return XCTFail("R") }
    }

    func testHistoryOpensAnEntryAndEscapeReturns() {
        let state = AppState(startServices: false)
        let palette = CommandPalette(state: state, entries: entries)
        XCTAssertNil(palette.handle(.character("h")))
        XCTAssertEqual(palette.page, CommandPalette.Page.history)
        guard case .open(let entry) = palette.handle(.character("2")) else { return XCTFail("2") }
        XCTAssertEqual(entry.text, "Entry 2")
        XCTAssertNil(palette.handle(.character("r")))
        XCTAssertNil(palette.handle(.cancel))
        XCTAssertEqual(palette.page, CommandPalette.Page.commands)
        XCTAssertEqual(palette.selection, CommandPalette.Row.command(.history))
        guard case .close = palette.handle(.cancel) else { return XCTFail("Escape") }
    }

    func testAnEmptyHistoryCannotBeOpened() {
        let palette = CommandPalette(state: AppState(startServices: false), entries: [])
        XCTAssertNil(palette.handle(.character("h")))
        XCTAssertEqual(palette.page, CommandPalette.Page.commands)
    }

    func testShortcutListReturnsToTheCommands() {
        let palette = CommandPalette(state: AppState(startServices: false), entries: entries)
        XCTAssertNil(palette.handle(.character("?")))
        XCTAssertEqual(palette.page, CommandPalette.Page.shortcuts)
        XCTAssertNil(palette.handle(.confirm))
        XCTAssertNil(palette.handle(.cancel))
        XCTAssertEqual(palette.page, CommandPalette.Page.commands)
    }

    func testKeyEvents() throws {
        func event(_ keyCode: UInt16, _ modifiers: NSEvent.ModifierFlags = []) throws -> NSEvent {
            try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
                                           context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: keyCode))
        }
        XCTAssertEqual(CommandPaletteManager.input(for: try event(36)), .confirm)
        XCTAssertEqual(CommandPaletteManager.input(for: try event(53)), .cancel)
        XCTAssertEqual(CommandPaletteManager.input(for: try event(125)), .down)
        XCTAssertEqual(CommandPaletteManager.input(for: try event(126)), .up)
        XCTAssertNil(CommandPaletteManager.input(for: try event(36, .command)))
        XCTAssertNil(CommandPaletteManager.input(for: try event(15, [.control, .option])))
        let key = try XCTUnwrap(KeyboardLayout.latinCharacter(keyCode: 15, shift: false))
        XCTAssertEqual(CommandPaletteManager.input(for: try event(15)), .character(key))
        XCTAssertTrue(key.isASCII)
    }

    func testSpeakingTheSelectionStopsActiveSpeech() {
        let state = AppState(startServices: false)
        state.ttsState = .paused
        state.speakSelection(from: nil)
        XCTAssertEqual(state.ttsState, .idle)
        XCTAssertFalse(state.showTTSWindow)
    }

    func testSpeakingDoesNotInterruptATranscription() {
        let state = AppState(startServices: false)
        state.isRecording = true
        state.transcriptionState = .recording
        state.currentTranscription = "text"
        state.speakSelection(from: nil)
        state.startOCR()
        XCTAssertTrue(state.isRecording)
        XCTAssertEqual(state.currentTranscription, "text")
        XCTAssertFalse(state.showTTSWindow)
        XCTAssertFalse(state.ocrCoordinator.isSelecting)
    }

    func testTheFrontWindowOfTheAppInUseIsThePasteDestination() {
        func window(_ id: CGWindowID, _ app: pid_t) -> WindowInfo {
            WindowInfo(id: id, ownerPID: app, ownerName: "App", windowTitle: "\(id)", bounds: .zero, isOnScreen: true)
        }
        let windows = [window(1, 10), window(2, 10), window(3, 20)]
        func destination(_ app: pid_t?, _ order: [CGWindowID]) -> CGWindowID? {
            FloatingWindowManager.defaultDestination(in: windows, of: app, frontToBack: order)?.id
        }
        XCTAssertEqual(destination(10, [3, 2, 1]), 2)
        XCTAssertEqual(destination(20, [1, 2, 3]), 3)
        XCTAssertNil(destination(30, [3, 2, 1]))
        XCTAssertNil(destination(nil, [3, 2, 1]))
        XCTAssertEqual(destination(getpid(), [3, 2, 1]), 3)
    }
}
