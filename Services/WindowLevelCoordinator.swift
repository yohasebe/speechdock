import AppKit

/// Decides the level of the speech panels.
///
/// They float above other apps when the setting asks for it, but while Settings (or a sheet on it) is the
/// window being used, they drop to the normal level so Settings can come to the
/// front. Using a panel again, or switching to another app, puts them back.
@MainActor
final class WindowLevelCoordinator {
    static let shared = WindowLevelCoordinator()

    static let settingsIdentifier = NSUserInterfaceItemIdentifier("settings")
    private static let speechPanelIdentifier = NSUserInterfaceItemIdentifier("speechPanel")

    private var settingsInUse = false

    /// Whether the open panel stays in front of other apps.
    var panelStaysInFront = true {
        didSet { if panelStaysInFront != oldValue { applyLevel() } }
    }
    private var observers: [NSObjectProtocol] = []

    private init() {}

    /// The level for a speech panel right now. Other floating tools (the
    /// menu, the mic button, subtitles) keep their own levels.
    func speechPanelLevel() -> NSWindow.Level { settingsInUse || !panelStaysInFront ? .normal : .floating }

    /// Follows which window is in use. Called once at launch.
    func startObserving() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
            MainActor.assumeIsolated {
                guard let window = note.object as? NSWindow else { return }
                WindowLevelCoordinator.shared.keyWindowChanged(to: window)
            }
        })
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { WindowLevelCoordinator.shared.setSettingsInUse(false, front: nil) }
        })
    }

    func keyWindowChanged(to window: NSWindow) {
        setSettingsInUse(Self.belongsToSettings(window), front: window)
    }

    /// Settings itself, or a sheet or alert attached to it.
    static func belongsToSettings(_ window: NSWindow) -> Bool {
        var current: NSWindow? = window
        while let candidate = current {
            if candidate.identifier == settingsIdentifier { return true }
            current = candidate.sheetParent ?? candidate.parent
        }
        return false
    }

    private func setSettingsInUse(_ inUse: Bool, front: NSWindow?) {
        guard inUse != settingsInUse else { return }
        settingsInUse = inUse
        applyLevel()
        // Changing a panel's level can order it in front of the window just made key
        // (Settings, or the menu panel); keep that window on top.
        front?.orderFront(nil)
    }

    private func applyLevel() {
        let level = speechPanelLevel()
        for panel in NSApp.windows where panel.identifier == Self.speechPanelIdentifier && panel.level != level {
            panel.level = level
        }
    }

    static func configureSavePanel(_ panel: NSSavePanel) {
        panel.contentMinSize = NSSize(width: 500, height: 350)
    }
}
