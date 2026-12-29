import AppKit
import SwiftUI

/// Shows the command palette over the app in use. The palette takes the keys
/// without making SpeechDock the active app, so the selection and the place to
/// paste into stay where the user left them.
@MainActor
final class CommandPaletteManager {
    static let shared = CommandPaletteManager()

    private static let windowLevel = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue - 2)

    private var panel: CommandPalettePanel?
    private var palette: CommandPalette?
    private weak var appState: AppState?
    /// The app in use when the palette opened.
    private var sourceApp: NSRunningApplication?
    private var clickMonitor: Any?
    /// What a pressed key chose. It runs when the key is up, so that a held key never types into the app behind.
    private var pending: (keyCode: UInt16, choice: CommandPalette.Choice)?

    var isVisible: Bool { panel != nil }

    private init() {}

    func toggle(appState: AppState) {
        if isVisible { close() } else { show(appState: appState) }
    }

    func show(appState: AppState) {
        close()
        // Escape belongs to the selection on the screen while it runs
        guard !appState.ocrCoordinator.isSelecting else { return NSSound.beep() }

        PermissionService.shared.refreshAllPermissions()
        let palette = CommandPalette(state: appState)
        let panel = CommandPalettePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let content = NSHostingView(rootView: CommandPaletteView(palette: palette, appState: appState) { [weak self] in self?.finish($0) }
            .onGeometryChange(for: CGSize.self) { $0.size } action: { [weak self] in self?.fit($0) })
        content.sizingOptions = []
        panel.contentView = content
        panel.title = NSLocalizedString("Command Palette", comment: "Window title")
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = Self.windowLevel
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = ToolWindowPolicy.currentSpace
        panel.isReleasedWhenClosed = false
        panel.onKey = { [weak self] in self?.handle($0) ?? false }
        panel.onResignKey = { [weak self] in self?.close() }

        self.panel = panel
        self.palette = palette
        self.appState = appState
        sourceApp = NSWorkspace.shared.frontmostApplication
        fit(content.fittingSize)
        panel.makeKeyAndOrderFront(nil)
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    func close() {
        guard let panel else { return }
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        pending = nil
        palette = nil
        self.panel = nil
        panel.onResignKey = nil
        panel.orderOut(nil)
    }

    /// Gives the panel its content's size. The top edge stays in place as pages change.
    private func fit(_ size: CGSize) {
        guard let panel, size.width > 0, size.height > 0 else { return }
        guard let screen = (panel.isVisible ? panel.screen : nil) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let top = area.maxY - max(24, min(area.height * 0.2, area.height - size.height - 24))
        panel.setFrame(NSRect(x: area.midX - size.width / 2, y: top - size.height, width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }

    // MARK: - Keys

    /// Returns whether the palette used the event.
    private func handle(_ event: NSEvent) -> Bool {
        guard let palette else { return false }
        if event.type == .keyUp {
            if let pending, pending.keyCode == event.keyCode { finish(pending.choice) }
            return true
        }
        guard let input = Self.input(for: event) else { return false }
        guard !event.isARepeat || (pending == nil && (input == .up || input == .down)) else { return true }
        // A new key replaces one whose release never came
        pending = nil
        if let choice = palette.handle(input) { pending = (event.keyCode, choice) }
        return true
    }

    /// What a key means, or nil for a combination that belongs to someone else.
    static func input(for event: NSEvent) -> CommandPalette.Input? {
        guard event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return nil }
        switch event.keyCode {
        case 36, 76: return .confirm
        case 53: return .cancel
        case 125: return .down
        case 126: return .up
        default: return KeyboardLayout.latinCharacter(for: event).map { .character($0) }
        }
    }

    private func finish(_ choice: CommandPalette.Choice) {
        guard let appState else { return close() }
        let app = sourceApp
        close()
        // The app behind gets the keys back first
        Task {
            try? await Task.sleep(for: .milliseconds(50))
            switch choice {
            case .close: break
            case .run(.speakSelection) where app == nil: NSSound.beep()
            case .run(let id): if !CommandPalette.run(id, in: appState, app: app) { NSSound.beep() }
            case .open(let entry): appState.openHistoryEntry(entry)
            }
        }
    }
}

/// A panel that takes the keys before any input method or control sees them.
private final class CommandPalettePanel: NSPanel {
    var onKey: ((NSEvent) -> Bool)?
    var onResignKey: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown || event.type == .keyUp, onKey?(event) == true { return }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}
