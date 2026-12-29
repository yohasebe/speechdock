import AppKit
import XCTest
@testable import SpeechDock

@MainActor
final class WindowLevelCoordinatorTests: XCTestCase {
    func testRepeatedPanelPresentationDoesNotEscalateLevel() {
        WindowLevelCoordinator.shared.panelStaysInFront = true
        for _ in 0..<110 { XCTAssertEqual(WindowLevelCoordinator.shared.speechPanelLevel(), .floating) }
    }

    func testSavePanelKeepsSystemLevelAndFitsSmallDisplay() {
        let panel = NSSavePanel()
        let systemLevel = panel.level
        WindowLevelCoordinator.configureSavePanel(panel)
        XCTAssertEqual(panel.level, systemLevel)
        XCTAssertLessThanOrEqual(panel.contentMinSize.width, 600)
        XCTAssertLessThanOrEqual(panel.contentMinSize.height, 400)
    }

    func testAlertAttachesToFloatingParent() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 400), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.level = .floating
        let alert = NSAlert()
        alert.messageText = "Test"
        WindowPresentation.alert(alert, parent: window)
        XCTAssertEqual(alert.window.sheetParent, window)
        window.endSheet(alert.window)
        window.orderOut(nil)
    }

    private func window(_ identifier: String, minimizable: Bool) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                              styleMask: minimizable ? [.titled, .closable, .miniaturizable] : [.titled, .closable],
                              backing: .buffered, defer: false)
        window.identifier = NSUserInterfaceItemIdentifier(identifier)
        window.isReleasedWhenClosed = false
        return window
    }

    func testSettingsInUseLowersOnlySpeechPanels() {
        let coordinator = WindowLevelCoordinator.shared
        coordinator.panelStaysInFront = true
        let panel = window("speechPanel", minimizable: true)
        panel.level = .floating
        let subtitle = window("subtitle", minimizable: false)
        subtitle.level = .floating
        let settings = window("settings", minimizable: true)
        defer { [panel, subtitle, settings].forEach { $0.close() } }

        coordinator.keyWindowChanged(to: settings)
        XCTAssertEqual(panel.level, .normal)
        XCTAssertEqual(subtitle.level, .floating)

        coordinator.keyWindowChanged(to: panel)
        XCTAssertEqual(panel.level, .floating)
    }

    func testPanelLeavesTheFrontOnlyWhenItsWorkEnds() {
        let coordinator = WindowLevelCoordinator.shared
        coordinator.panelStaysInFront = true
        let panel = window("speechPanel", minimizable: true)
        let other = window("other", minimizable: true)
        defer { [panel, other].forEach { $0.close() }; coordinator.panelStaysInFront = true }
        panel.level = coordinator.speechPanelLevel()
        other.orderFrontRegardless()
        panel.orderFrontRegardless()

        coordinator.panelStaysInFront = false
        XCTAssertEqual(panel.level, .normal)
        XCTAssertLessThan(panel.orderedIndex, other.orderedIndex)
        other.orderFrontRegardless()
        XCTAssertGreaterThan(panel.orderedIndex, other.orderedIndex)
        coordinator.panelStaysInFront = true
        XCTAssertLessThan(panel.orderedIndex, other.orderedIndex)
    }

    func testShortcutLeavesPanelHiddenForSubtitles() {
        let state = AppState(startServices: false)
        let before = (state.subtitleModeEnabled, state.subtitleHidePanelWhenActive)
        defer { (state.subtitleModeEnabled, state.subtitleHidePanelWhenActive) = before }
        state.subtitleHidePanelWhenActive = true
        state.subtitleModeEnabled = false
        XCTAssertTrue(state.bringsPanelBackFirst)
        state.subtitleModeEnabled = true
        XCTAssertFalse(state.bringsPanelBackFirst)
        state.subtitleHidePanelWhenActive = false
        XCTAssertTrue(state.bringsPanelBackFirst)
    }

    func testWhenPanelsStayInFront() {
        let state = AppState(startServices: false)
        XCTAssertEqual(state.panelStyle, .whileInUse)
        XCTAssertFalse(state.panelStaysInFront)
        for speech in [TTSState.loading, .speaking, .paused] {
            state.ttsState = speech
            XCTAssertTrue(state.panelStaysInFront)
        }
        state.panelStyle = .never
        XCTAssertFalse(state.panelStaysInFront)
        state.ttsState = .idle
        state.panelStyle = .always
        XCTAssertTrue(state.panelStaysInFront)
        state.panelStyle = .whileInUse
        state.transcriptionState = .recording
        XCTAssertTrue(state.panelStaysInFront)
        state.transcriptionState = .idle
        XCTAssertFalse(state.panelStaysInFront)
    }

    func testWindowsAttachedToSettingsCountAsSettings() {
        let settings = window("settings", minimizable: true)
        let child = window("", minimizable: false)
        let other = window("speechPanel", minimizable: false)
        defer { [settings, child, other].forEach { $0.close() } }
        settings.addChildWindow(child, ordered: .above)

        XCTAssertTrue(WindowLevelCoordinator.belongsToSettings(settings))
        XCTAssertTrue(WindowLevelCoordinator.belongsToSettings(child))
        XCTAssertFalse(WindowLevelCoordinator.belongsToSettings(other))
    }
}
