import AppKit
import SwiftUI

/// Manages the subtitle overlay window lifecycle and updates
@MainActor
final class SubtitleOverlayManager {
    static let shared = SubtitleOverlayManager()

    private var overlayWindow: NSWindow?
    private weak var appState: AppState?
    private var isHiding = false
    private var windowMoveObserver: Any?
    private var currentScreenFrame: NSRect = .zero
    private var positionSaveTimer: Timer?

    /// Flag to prevent updatePosition() calls during drag
    private(set) var isDragging = false

    /// Height for the most lines the subtitles show; saved positions refer to a window of this height.
    /// Whether the window keeps its lower edge when its height changes; otherwise its upper edge.
    private var keepsLowerEdge = true
    private var isFitting = false

    /// Window level for subtitle overlay (above most windows but below system UI)
    private static let subtitleWindowLevel = NSWindow.Level(rawValue: Int(NSWindow.Level.floating.rawValue) + 1)

    private init() {}

    deinit {
        positionSaveTimer?.invalidate()
        positionSaveTimer = nil
        if let observer = windowMoveObserver {
            NotificationCenter.default.removeObserver(observer)
            windowMoveObserver = nil
        }
    }

    /// Show the subtitle overlay on the specified screen
    /// - Parameter screen: The screen to show the overlay on. If nil, uses main screen.
    func show(appState: AppState, on screen: NSScreen? = nil) {
        self.appState = appState

        let targetScreen = screen ?? overlayWindow?.screen ?? screenOfCustomPosition(appState) ?? NSScreen.main ?? NSScreen.screens.first

        // Hide existing window if any (without animation to avoid delays)
        if let existingWindow = overlayWindow {
            removeWindowMoveObserver()
            existingWindow.orderOut(nil)
            overlayWindow = nil
        }

        guard let targetScreen = targetScreen else { return }

        // Store current screen frame for position validation
        currentScreenFrame = targetScreen.frame

        // Calculate window frame
        let screenFrame = targetScreen.visibleFrame  // Use visibleFrame to account for menu bar and dock
        let windowWidth = min(screenFrame.width * 0.92, 1600)  // Cap max width
        // Calculate height based on max lines + header + padding
        let lineHeight = appState.subtitleFontSize * 1.4
        let textAreaHeight = lineHeight * CGFloat(appState.subtitleMaxLines)
        let windowHeight = textAreaHeight + 84  // header (24) + padding
        var windowFrame: NSRect

        if appState.subtitleUseCustomPosition {
            // Use saved custom position, but validate it's within current screen bounds
            keepsLowerEdge = appState.subtitleCustomKeepsLowerEdge
            var x = appState.subtitleCustomX
            var y = keepsLowerEdge ? appState.subtitleCustomY : appState.subtitleCustomY - windowHeight

            // Ensure the window is within screen bounds
            let fullScreenFrame = targetScreen.visibleFrame
            x = max(fullScreenFrame.minX, min(x, fullScreenFrame.maxX - windowWidth))
            y = max(fullScreenFrame.minY, min(y, fullScreenFrame.maxY - windowHeight))

            windowFrame = NSRect(
                x: x,
                y: y,
                width: windowWidth,
                height: windowHeight
            )
        } else if appState.subtitlePosition == .top {
            keepsLowerEdge = false
            windowFrame = NSRect(
                x: screenFrame.origin.x + (screenFrame.width - windowWidth) / 2,
                y: screenFrame.maxY - windowHeight - 20,
                width: windowWidth,
                height: windowHeight
            )
        } else {
            keepsLowerEdge = true
            windowFrame = NSRect(
                x: screenFrame.origin.x + (screenFrame.width - windowWidth) / 2,
                y: screenFrame.origin.y + 20,
                width: windowWidth,
                height: windowHeight
            )
        }
        dprint("SubtitleOverlayManager: Screen frame: \(targetScreen.frame), visible: \(screenFrame)")
        dprint("SubtitleOverlayManager: Window frame: \(windowFrame)")


        // Create the overlay window
        let window = NSPanel(
            contentRect: windowFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        // Configure window properties
        window.identifier = NSUserInterfaceItemIdentifier("subtitle")
        window.hidesOnDeactivate = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = Self.subtitleWindowLevel
        window.isMovableByWindowBackground = false // Explicit handle in SubtitleOverlayView.
        window.hasShadow = false
        // Remove .stationary to allow free movement
        window.collectionBehavior = ToolWindowPolicy.currentSpace
        window.isReleasedWhenClosed = false

        // Set up SwiftUI content view
        let contentView = SubtitleOverlayView()
            .environment(appState)

        window.contentView = NSHostingView(rootView: contentView)
        WindowPlacement.fit(window)
        window.orderFrontRegardless()

        self.overlayWindow = window

        // Observe window move events to save position
        setupWindowMoveObserver(for: window)
        dprint("SubtitleOverlayManager: Overlay shown on screen: \(targetScreen.localizedName)")

    }

    /// Hide the subtitle overlay
    func hide() {
        // Prevent re-entrant calls
        guard !isHiding else { return }
        isHiding = true

        // Remove observer
        removeWindowMoveObserver()

        // Capture window reference before clearing
        let windowToHide = overlayWindow
        overlayWindow = nil

        // Hide the window
        windowToHide?.orderOut(nil)

        isHiding = false
        dprint("SubtitleOverlayManager: Overlay hidden")

    }

    /// The screen that a position chosen by dragging is on.
    private func screenOfCustomPosition(_ appState: AppState) -> NSScreen? {
        guard appState.subtitleUseCustomPosition else { return nil }
        let inside = NSPoint(x: appState.subtitleCustomX + 1,
                             y: appState.subtitleCustomY + (appState.subtitleCustomKeepsLowerEdge ? 1 : -1))
        return NSScreen.screens.first { $0.frame.contains(inside) }
    }

    /// Give the window the height of what it shows.
    func fitHeight(_ height: CGFloat) {
        guard let window = overlayWindow, height > 0 else { return }
        var frame = window.frame
        let height = height.rounded(.up)
        guard abs(frame.height - height) > 0.5 else { return }
        if !keepsLowerEdge { frame.origin.y = frame.maxY - height }
        frame.size.height = height
        if let visible = window.screen?.visibleFrame {
            frame.origin.y = max(visible.minY, min(frame.origin.y, visible.maxY - height))
        }
        isFitting = true
        window.setFrame(frame, display: true)
        isFitting = false
    }

    /// Update the overlay position (top/bottom or custom)
    func updatePosition() {
        guard let appState = appState, overlayWindow != nil else { return }
        // Recreate the window with new position
        show(appState: appState)
    }

    /// Check if overlay is currently visible
    var isVisible: Bool {
        overlayWindow?.isVisible ?? false
    }

    /// Reset to preset position (clear custom position)
    func resetToPresetPosition() {
        guard let appState = appState else { return }
        appState.subtitleUseCustomPosition = false
        updatePosition()
    }

    // MARK: - Private Methods

    private func setupWindowMoveObserver(for window: NSWindow) {
        windowMoveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.windowDidMove() }
        }
    }

    private func removeWindowMoveObserver() {
        if let observer = windowMoveObserver {
            NotificationCenter.default.removeObserver(observer)
            windowMoveObserver = nil
        }
        cancelPendingSave()
        isDragging = false
    }

    private func windowDidMove() {
        guard overlayWindow != nil, appState != nil, !isFitting else { return }

        // Mark as dragging to prevent updatePosition() calls
        isDragging = true

        // Cancel any pending save
        positionSaveTimer?.invalidate()

        // Debounce: save position after dragging stops (200ms delay)
        positionSaveTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.saveWindowPosition()
            }
        }
    }

    private func saveWindowPosition() {
        guard let window = overlayWindow, let appState = appState else { return }

        // Save the position
        let frame = window.frame
        // The edge nearer to the end of the screen stays where it is when the height changes
        keepsLowerEdge = frame.midY < (window.screen?.visibleFrame ?? currentScreenFrame).midY
        appState.subtitleCustomKeepsLowerEdge = keepsLowerEdge
        appState.subtitleCustomX = frame.origin.x
        appState.subtitleCustomY = keepsLowerEdge ? frame.minY : frame.maxY

        // Set custom position flag without triggering updatePosition
        if !appState.subtitleUseCustomPosition {
            appState.setCustomPositionFlag(true)
        }

        // Clear dragging flag
        isDragging = false
        dprint("SubtitleOverlayManager: Position saved at (\(frame.origin.x), \(frame.origin.y))")

    }

    private func cancelPendingSave() {
        positionSaveTimer?.invalidate()
        positionSaveTimer = nil
    }
}
