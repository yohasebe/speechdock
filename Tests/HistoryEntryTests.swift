import AppKit
import SwiftUI
import XCTest
@testable import SpeechDock

@MainActor
final class HistoryEntryTests: XCTestCase {
    private let entry = TranscriptionHistoryEntry(id: UUID(), date: Date(), provider: "macOS", text: "Past text", wordCount: 2)

    func testHistoryCannotBeOpenedDuringATranscription() {
        let state = AppState(startServices: false)
        XCTAssertFalse(state.isTranscriptionBusy)
        for busy in [TranscriptionState.preparing, .recording, .transcribingFile, .processing] {
            state.transcriptionState = busy
            XCTAssertTrue(state.isTranscriptionBusy)
            state.currentTranscription = "In progress"
            state.openHistoryEntry(entry)
            XCTAssertEqual(state.currentTranscription, "In progress")
        }
        state.transcriptionState = .error("Failed")
        XCTAssertFalse(state.isTranscriptionBusy)
        state.isRecording = true
        XCTAssertTrue(state.isTranscriptionBusy)
    }

    func testReplacedTextComesBackWithUndo() throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 200), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let editor = FocusableTextView(frame: window.contentView!.bounds)
        editor.isRichText = false
        editor.allowsUndo = true
        window.contentView = editor
        editor.string = "Edited text"
        editor.isEditable = false
        let undo = try XCTUnwrap(editor.undoManager)
        undo.beginUndoGrouping()
        editor.replaceAllText(with: entry.text)
        undo.endUndoGrouping()
        XCTAssertEqual(editor.string, entry.text)
        undo.undo()
        XCTAssertEqual(editor.string, "Edited text")
    }

    func testRecordingFromATranslationAddsToTheOriginal() throws {
        let state = AppState(startServices: false)
        state.currentTranscription = "Original"
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 400), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: TranscriptionFloatingView(appState: state, onConfirm: { _ in }, onCancel: {}))
        settle(window)
        let editor = try XCTUnwrap(PanelTextViewHolder.shared.textView)
        state.originalTextBeforeTranslation = "Original"
        state.translationState = .translated("Translated")
        settle(window)
        XCTAssertEqual(editor.string, "Translated")
        XCTAssertEqual(state.transcriptionPanelText, "Original")

        state.returnToOriginalText()
        state.transcriptionState = .preparing
        settle(window)
        let service = RealtimeSTTFactory.makeService(for: .macOS)
        state.realtimeSTTService = service
        state.realtimeSTT(service, didReceivePartialResult: "and more")
        settle(window)
        XCTAssertEqual(editor.string, "Original and more")
    }

    func testUnsavedTextComesBackAfterAnotherFeature() {
        let state = AppState(startServices: false)
        defer { state.leavePanels() }
        state.showSTTPanel(allowAutoStart: false)
        state.transcriptionPanelText = "Draft"
        state.leavePanels()
        XCTAssertFalse(state.showFloatingWindow)
        state.showSTTPanel(allowAutoStart: false)
        XCTAssertEqual(state.currentTranscription, "Draft")

        state.cancelRecording()
        state.showSTTPanel(allowAutoStart: false)
        XCTAssertEqual(state.currentTranscription, "")
    }

    func testDraftSurvivesAHistoryEntryOpenedOverIt() {
        let state = AppState(startServices: false)
        defer { state.leavePanels() }
        state.showSTTPanel(allowAutoStart: false)
        state.transcriptionPanelText = "Draft"
        state.leavePanels()
        state.openHistoryEntry(entry)
        XCTAssertEqual(state.currentTranscription, entry.text)
        state.cancelRecording()
        state.showSTTPanel(allowAutoStart: false)
        XCTAssertEqual(state.currentTranscription, "Draft")
    }

    func testWrittenSpeechTextSurvivesOtherText() {
        let state = AppState(startServices: false)
        defer { state.leavePanels() }
        state.showTTSPanel()
        state.speechPanelText = "Written"
        state.showTTSPanelWithText("Read from the screen")
        state.speechPanelText = "Read from the screen"
        state.hideTTSPanel()
        state.showTTSPanel()
        XCTAssertEqual(state.ttsText, "Written")
    }

    func testSpeechWaitsForTheFloatingMic() {
        let state = AppState(startServices: false)
        state.startedByFloatingMic = true
        state.isRecording = true
        state.transcriptionState = .recording
        state.currentTranscription = "Spoken"
        state.showTTSPanelWithText("Read from the screen")
        XCTAssertFalse(state.showTTSWindow)
        XCTAssertTrue(state.isRecording)
        XCTAssertEqual(state.currentTranscription, "Spoken")
    }

    func testPasteTargetIsTheAppOfTheChosenWindow() throws {
        let manager = FloatingWindowManager()
        XCTAssertNil(manager.pasteTarget)
        let app = try XCTUnwrap(NSWorkspace.shared.runningApplications.first { $0.processIdentifier != getpid() && $0.processIdentifier > 0 })
        func window(of pid: pid_t) -> WindowInfo {
            WindowInfo(id: 1, ownerPID: pid, ownerName: "App", windowTitle: "", bounds: .zero, isOnScreen: true)
        }
        manager.selectWindow(window(of: app.processIdentifier))
        XCTAssertEqual(manager.pasteTarget?.processIdentifier, app.processIdentifier)
        manager.selectWindow(window(of: getpid()))
        XCTAssertNil(manager.pasteTarget)
    }

    func testOwnTextStaysADraftWhenFetchedAgain() {
        var kept = KeptTexts()
        kept.keep("Draft")
        kept.keep("Draft", isDraft: false)
        kept.keep("Selection", isDraft: false)
        XCTAssertEqual((0..<2).map { _ in kept.takeLast().text }, ["Selection", "Draft"])
    }

    func testKeptTexts() {
        var kept = KeptTexts()
        kept.keep("Draft")
        kept.keep("Selection 1", isDraft: false)
        kept.keep("Selection 2", isDraft: false)
        kept.keep("")
        XCTAssertEqual((0..<3).map { _ in kept.takeLast().text }, ["Selection 2", "Draft", ""])
    }

    func testUndoInThePanelRestoresTheTextBeforeTranslation() throws {
        for translated in [false, true] {
            let state = AppState(startServices: false)
            state.currentTranscription = "Edited text"
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 400), styleMask: .titled, backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: TranscriptionFloatingView(appState: state, onConfirm: { _ in }, onCancel: {}))
            settle(window)
            let editor = try XCTUnwrap(PanelTextViewHolder.shared.textView)
            if translated {
                state.originalTextBeforeTranslation = "Edited text"
                state.translationState = .translated("Translated text")
                settle(window)
                XCTAssertEqual(editor.string, "Translated text")
            }
            state.showFloatingWindow = true
            state.openHistoryEntry(entry)
            settle(window)
            XCTAssertEqual(editor.string, entry.text)
            XCTAssertEqual(state.currentTranscription, entry.text)
            XCTAssertFalse(state.translationState.isTranslated)
            try XCTUnwrap(editor.undoManager).undo()
            settle(window)
            XCTAssertEqual(editor.string, "Edited text")
            XCTAssertEqual(state.currentTranscription, "Edited text")
            try XCTUnwrap(editor.undoManager).redo()
            settle(window)
            XCTAssertEqual(state.currentTranscription, entry.text)
        }
    }

    private func settle(_ window: NSWindow) {
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    func testDayNamesToday() {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.doesRelativeDateFormatting = true
        XCTAssertEqual(entry.formattedDay, formatter.string(from: Date()))
    }
}
