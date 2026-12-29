import AppKit
import XCTest
@testable import SpeechDock

@MainActor
final class StatusMenuTests: XCTestCase {
    private func titles(_ state: AppState) -> [String] {
        let menu = StatusMenu(appState: state)
        menu.menuNeedsUpdate(menu.menu)
        return menu.menu.items.map(\.title)
    }

    private func item(_ key: String, in state: AppState) throws -> NSMenuItem {
        let menu = StatusMenu(appState: state)
        menu.menuNeedsUpdate(menu.menu)
        return try XCTUnwrap(menu.menu.items.first { $0.title == NSLocalizedString(key, comment: "") }, key)
    }

    func testSpeechItemStopsWhileSpeaking() throws {
        let state = AppState(startServices: false)
        XCTAssertNoThrow(try item("Speak Selected Text", in: state))
        for active in [TTSState.speaking, .paused, .loading] {
            state.ttsState = active
            XCTAssertNoThrow(try item("Stop Speaking", in: state))
            XCTAssertFalse(titles(state).contains(NSLocalizedString("Speak Selected Text", comment: "")))
        }
    }

    func testOneStopItemWhileRecording() throws {
        let state = AppState(startServices: false)
        let stop = NSLocalizedString("Stop Recording", comment: "")
        XCTAssertFalse(titles(state).contains(stop))
        state.isRecording = true
        for panel in [true, false] {
            state.startedByFloatingMic = !panel
            XCTAssertEqual(titles(state).filter { $0 == stop }.count, 1)
            XCTAssertTrue(try item("Stop Recording", in: state).isEnabled)
            XCTAssertFalse(try item(panel ? "Record with Floating Mic" : "Transcription", in: state).isEnabled)
        }
    }

    func testDisplayItemsShowTheirState() throws {
        let state = AppState(startServices: false)
        let wasOn = state.subtitleModeEnabled
        defer { state.subtitleModeEnabled = wasOn }
        state.subtitleModeEnabled = false
        XCTAssertEqual(try item("Subtitles", in: state).state, .off)
        // The mic item only shows and hides the button, so it carries no recording shortcut.
        XCTAssertEqual(try item("Show Floating Mic", in: state).keyEquivalent, "")
    }

    func testEveryItemShowsAnImage() {
        let state = AppState(startServices: false)
        let menu = StatusMenu(appState: state)
        withExtendedLifetime(state) { menu.menuNeedsUpdate(menu.menu) }
        XCTAssertTrue(menu.menu.items.contains { $0.title == NSLocalizedString("Transcription", comment: "") })
        for item in menu.menu.items where !item.isSeparatorItem {
            XCTAssertNotNil(item.image, item.title)
            if item.responds(to: Selector(("setPreferredImageVisibility:"))) {
                XCTAssertEqual(item.value(forKey: "preferredImageVisibility") as? Int, 1, item.title)
            }
        }
    }

    func testMenuKeyEquivalents() {
        XCTAssertEqual(KeyCombo(key: .space, modifiers: [.command, .shift]).menuKeyEquivalent, " ")
        XCTAssertEqual(KeyCombo.ttsDefault.menuKeyEquivalent, "t")
        XCTAssertEqual(KeyCombo.commandPaletteDefault.menuKeyEquivalent, "/")
        XCTAssertEqual(KeyCombo(key: .f5, modifiers: []).menuKeyEquivalent?.unicodeScalars.first?.value, UInt32(NSF5FunctionKey))
        XCTAssertNil(KeyCombo(key: .volumeUp, modifiers: []).menuKeyEquivalent)
    }
}
