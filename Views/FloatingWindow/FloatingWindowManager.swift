import AppKit
import SwiftUI

/// Custom NSWindow that can become key window even when borderless
/// This allows text input in borderless floating windows
class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Result of validating paste destination
enum PasteDestinationStatus {
    case valid
    case appTerminated
    case windowClosed
}

@MainActor
final class FloatingWindowManager: ObservableObject {
    // MARK: - Window Dimension Constants
    // These dimensions are tuned for typical content size and screen real estate

    /// STT panel initial size
    private static let sttWindowSize = NSSize(width: 720, height: 380)

    /// TTS panel initial size
    private static let ttsWindowSize = NSSize(width: 720, height: 380)

    /// Minimum window size (ensures all controls remain visible)
    private static let windowMinSize = NSSize(width: 600, height: 280)

    // MARK: - Properties

    private var floatingWindow: NSWindow?
    private var previousApp: NSRunningApplication?
    @Published var isVisible = false
    /// Whether the panel is off the screen without being minimized.
    var isHidden: Bool { floatingWindow.map { !$0.isVisible && !$0.isMiniaturized } ?? true }

    /// Whether the panel is minimized, hidden, or behind a window of another app.
    var isCovered: Bool {
        guard let window = floatingWindow, window.isVisible, !window.isMiniaturized else { return true }
        // Being used, whatever lies over it
        if NSApp.isActive, window.isKeyWindow { return false }
        let above = CGWindowListCopyWindowInfo(.optionOnScreenAboveWindow, CGWindowID(window.windowNumber)) as? [[String: Any]] ?? []
        let own = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(window.windowNumber)) as? [[String: Any]] ?? []
        guard let frame = own.first.flatMap(Self.bounds) else { return false }
        return above.contains {
            $0[kCGWindowLayer as String] as? Int == 0
                && ($0[kCGWindowAlpha as String] as? Double ?? 1) > 0
                && $0[kCGWindowOwnerPID as String] as? pid_t != getpid()
                && Self.bounds($0)?.intersects(frame) == true
        }
    }

    private static func bounds(_ info: [String: Any]) -> CGRect? {
        guard let bounds = info[kCGWindowBounds as String] as? NSDictionary else { return nil }
        return CGRect(dictionaryRepresentation: bounds)
    }

    var parentWindow: NSWindow? { floatingWindow }
    private var windowBecameKeyObserver: NSObjectProtocol?
    private var windowWillCloseObserver: NSObjectProtocol?
    private var keyboardEventMonitor: Any?
    private var storedOnCancel: (() -> Void)?
    private var storedOnClose: (() -> Void)?

    /// Shared window frame for STT/TTS panels (persisted across panel switches)
    private var sharedWindowFrame: NSRect?

    /// UserDefaults key for persisting window frame
    private static let windowFrameKey = "panelWindowFrame"

    /// Weak reference to AppState for stopping STT/TTS on window close
    private weak var currentAppState: AppState?

    /// List of available windows for insertion target
    @Published var availableWindows: [WindowInfo] = []
    /// Currently selected window for text insertion
    @Published var selectedWindow: WindowInfo?

    /// Alert state for invalid paste destination
    @Published var showDestinationAlert: Bool = false
    @Published var destinationAlertMessage: String = ""

    deinit {
        // Clean up all observers and monitors (defensive cleanup for future changes)
        if let observer = windowBecameKeyObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = windowWillCloseObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let monitor = keyboardEventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    func showFloatingWindow(
        appState: AppState,
        onConfirm: @escaping (String) -> Void,
        onCancel: @escaping () -> Void
    ) {
        // Close spelling panel if open
        NSSpellChecker.shared.spellingPanel.orderOut(nil)

        // Save frame before closing existing window
        saveWindowFrame()

        // Close any existing window first and recreate with current style
        if let window = floatingWindow {
            window.orderOut(nil)
            ActivationPolicyCoordinator.shared.windowDidHide(window)
        }
        floatingWindow = nil

        floatingWindow = createWindow(title: "Transcription", size: Self.sttWindowSize)

        // Store cancel callback and appState for use when window is closed externally
        storedOnCancel = onCancel
        currentAppState = appState

        let contentView = TranscriptionFloatingView(
            appState: appState,
            onConfirm: onConfirm,
            onCancel: onCancel
        )

        // Remember the currently active app before showing our window
        previousApp = NSWorkspace.shared.frontmostApplication

        // Get available windows and select the frontmost one by default
        refreshAvailableWindows()

        setContent(contentView)
        restoreWindowFrame()

        // Set up observer to handle window close (stop recording if active)
        setupWindowCloseObserver()

        // Become regular app to ensure proper window activation
        // This is essential for accessory apps to receive keyboard focus
        if let window = floatingWindow { ActivationPolicyCoordinator.shared.windowWillShow(window) }

        // For a panel that does not stay in front, give macOS time to process the activation policy change
        // This ensures the Dock icon appears before the window is shown
        if !appState.panelStaysInFront {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))
        }

        // Activate app first, then show window
        NSApp.activate(ignoringOtherApps: true)

        // Show window and bring to front
        orderFront()
        isVisible = true

        // Start with the text area focused (as in the TTS panel), not the first control
        setupTextViewFocusObserver()

        // Activate window with retry (needed for apps launched via `open` command)
        activateWindowWithRetry()

        // Set up Cmd+W keyboard shortcut handler
        setupKeyboardEventMonitor()
    }

    /// Refresh the list of available windows
    func refreshAvailableWindows() {
        var windows = WindowService.shared.getAvailableWindows()

        // Sort so that the previous app's windows are at the top
        if let previousApp = previousApp {
            let previousPID = previousApp.processIdentifier
            windows.sort { w1, w2 in
                let w1IsPrevious = w1.ownerPID == previousPID
                let w2IsPrevious = w2.ownerPID == previousPID
                if w1IsPrevious && !w2IsPrevious {
                    return true
                } else if !w1IsPrevious && w2IsPrevious {
                    return false
                } else {
                    // Both same priority, sort by app name then window title
                    return (w1.ownerName, w1.windowTitle) < (w2.ownerName, w2.windowTitle)
                }
            }
        }

        availableWindows = windows

        // A destination that has gone is kept, so that pasting says so and asks for
        // another instead of using a window nobody chose.
        if selectedWindow == nil {
            selectedWindow = Self.defaultDestination(in: availableWindows, of: previousApp?.processIdentifier,
                                                     frontToBack: WindowService.shared.windowIDsFrontToBack())
        }

        // Start loading thumbnails asynchronously
        loadThumbnailsAsync()
    }

    /// The window to paste into unless the user chooses one: the front window of the app in use,
    /// or the front window of all when SpeechDock itself was in use.
    static func defaultDestination(in windows: [WindowInfo], of app: pid_t?, frontToBack: [CGWindowID]) -> WindowInfo? {
        frontToBack.lazy.compactMap { id in windows.first { $0.id == id && (app == getpid() || $0.ownerPID == app) } }.first
    }

    /// Load thumbnails for all available windows asynchronously
    private func loadThumbnailsAsync() {
        for (index, window) in availableWindows.enumerated() {
            // Skip if thumbnail already loaded
            guard window.thumbnail == nil else { continue }

            Task {
                let thumbnail = await WindowService.shared.generateThumbnailAsync(
                    for: window.id,
                    bounds: window.bounds
                )
                // Update on main thread
                await MainActor.run {
                    // Check if window still exists at this index
                    guard index < self.availableWindows.count,
                          self.availableWindows[index].id == window.id else { return }
                    self.availableWindows[index].thumbnail = thumbnail
                }
            }
        }
    }

    /// Load thumbnail for a specific window if not already loaded
    func loadThumbnailIfNeeded(for windowID: CGWindowID) {
        guard let index = availableWindows.firstIndex(where: { $0.id == windowID }),
              availableWindows[index].thumbnail == nil else { return }

        let window = availableWindows[index]
        Task {
            let thumbnail = await WindowService.shared.generateThumbnailAsync(
                for: window.id,
                bounds: window.bounds
            )
            await MainActor.run {
                // Check if window still exists at this index
                guard index < self.availableWindows.count,
                      self.availableWindows[index].id == windowID else { return }
                self.availableWindows[index].thumbnail = thumbnail
            }
        }
    }

    /// Select a specific window for text insertion
    func selectWindow(_ window: WindowInfo) {
        selectedWindow = window
    }

    /// Validate that the paste destination still exists
    /// Returns the status and shows alert if invalid
    func validatePasteDestination() -> PasteDestinationStatus {
        guard let window = selectedWindow else {
            return .valid
        }

        let (appExists, windowExists) = WindowService.shared.checkWindowExists(window)

        if !appExists {
            showDestinationUnavailableAlert(
                message: String(format: NSLocalizedString("The application \"%@\" has been terminated. Please select another destination.", comment: "Paste destination unavailable"), window.ownerName)
            )
            refreshAvailableWindows()
            return .appTerminated
        }

        if !windowExists {
            showDestinationUnavailableAlert(
                message: String(format: NSLocalizedString("The window \"%@\" has been closed. Please select another destination.", comment: "Paste destination unavailable"), window.displayName)
            )
            refreshAvailableWindows()
            return .windowClosed
        }

        return .valid
    }

    /// Show alert using NSAlert for immediate display
    private func showDestinationUnavailableAlert(message: String) {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("Paste Destination Unavailable", comment: "Paste destination alert title")
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))

        // Show alert attached to floating window if available
        if let window = floatingWindow {
            alert.beginSheetModal(for: window) { _ in }
        } else {
            alert.runModal()
        }
    }

    /// Dismiss the destination alert (kept for compatibility)
    func dismissDestinationAlert() {
        showDestinationAlert = false
        destinationAlertMessage = ""
    }

    private func createWindow(title: String, size: NSSize) -> KeyableWindow {

        let window = KeyableWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )

        window.identifier = NSUserInterfaceItemIdentifier("speechPanel")
        window.collectionBehavior = ToolWindowPolicy.inputPanel
        window.level = WindowLevelCoordinator.shared.speechPanelLevel()
        window.isReleasedWhenClosed = false
        window.hasShadow = true
        window.title = NSLocalizedString(title, comment: "Speech panel title")
        window.toolbarStyle = .unifiedCompact
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = Palette.windowNS
        window.minSize = Self.windowMinSize

        return window
    }

    /// Shows a panel's view; its toolbar becomes the window's.
    private func setContent(_ view: some View) {
        let host = NSHostingView(rootView: view)
        host.sceneBridgingOptions = [.toolbars]
        host.sizingOptions = [.minSize]
        floatingWindow?.contentView = host
    }

    /// Save the current window frame for sharing between STT/TTS panels
    private func saveWindowFrame() {
        guard let window = floatingWindow else { return }
        sharedWindowFrame = window.frame

        // Persist to UserDefaults
        let frameString = NSStringFromRect(window.frame)
        UserDefaults.standard.set(frameString, forKey: Self.windowFrameKey)
    }

    /// Restore the shared window frame, or center if none saved
    private func restoreWindowFrame() {
        guard let window = floatingWindow else { return }

        // Try to use in-memory frame first, then UserDefaults
        if sharedWindowFrame == nil {
            if let frameString = UserDefaults.standard.string(forKey: Self.windowFrameKey) {
                sharedWindowFrame = NSRectFromString(frameString)
            }
        }

        if let frame = sharedWindowFrame {
            window.setFrame(WindowPlacement.fit(frame, visibleFrames: NSScreen.screens.map(\.visibleFrame)), display: true)
            return
        }

        // Fall back to centering
        centerWindow()
    }

    private func centerWindow() {
        guard let window = floatingWindow,
              let screen = NSScreen.main else { return }

        let screenFrame = screen.visibleFrame
        let windowSize = window.frame.size

        // Center the window on screen
        let x = screenFrame.midX - windowSize.width / 2
        let y = screenFrame.midY - windowSize.height / 2

        window.setFrameOrigin(NSPoint(x: x, y: y))
    }

    func showTTSFloatingWindow(
        appState: AppState,
        onClose: @escaping () -> Void
    ) {
        // Close spelling panel if open
        NSSpellChecker.shared.spellingPanel.orderOut(nil)

        // Store close callback and appState for use when window is closed externally
        storedOnClose = onClose
        currentAppState = appState

        // Save frame before closing existing window
        saveWindowFrame()

        // Close any existing window first
        if let window = floatingWindow {
            window.orderOut(nil)
            ActivationPolicyCoordinator.shared.windowDidHide(window)
        }
        floatingWindow = nil

        floatingWindow = createWindow(title: "Speech", size: Self.ttsWindowSize)

        let contentView = TTSFloatingView(appState: appState)

        // Remember the currently active app before showing our window
        previousApp = NSWorkspace.shared.frontmostApplication

        setContent(contentView)
        restoreWindowFrame()

        // Set up observer to handle window close (stop TTS if active)
        setupWindowCloseObserver()

        // Become regular app to ensure proper window activation
        // This is essential for accessory apps to receive keyboard focus
        if let window = floatingWindow { ActivationPolicyCoordinator.shared.windowWillShow(window) }

        // For a panel that does not stay in front, give macOS time to process the activation policy change
        // This ensures the Dock icon appears before the window is shown
        if !appState.panelStaysInFront {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))
        }

        // Activate app first, then show window
        NSApp.activate(ignoringOtherApps: true)

        // Show window and bring to front
        orderFront()
        isVisible = true

        // Set up observer to focus text view when window becomes key
        setupTextViewFocusObserver()

        // Activate window with retry (needed for apps launched via `open` command)
        activateWindowWithRetry()

        // Set up Cmd+W keyboard shortcut handler
        setupKeyboardEventMonitor()
    }

    /// Puts the panel in front even before the app is active; `makeKeyAndOrderFront`
    /// would leave it behind the active app's windows.
    private func orderFront() {
        if floatingWindow?.isMiniaturized == true { floatingWindow?.deminiaturize(nil) }
        floatingWindow?.makeKey()
        floatingWindow?.orderFrontRegardless()
    }

    /// Retry activation until window becomes key
    /// Apps launched via LaunchServices (`open` command) may need multiple attempts
    private func activateWindowWithRetry(attempt: Int = 0) {
        guard let window = floatingWindow, attempt < 15 else { return }

        if window.isKeyWindow { return }

        NSApp.activate(ignoringOtherApps: true)
        orderFront()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self] in
            self?.activateWindowWithRetry(attempt: attempt + 1)
        }
    }

    /// Set up observer to focus text view when window becomes key
    private func setupTextViewFocusObserver() {
        // Remove any existing observer
        if let observer = windowBecameKeyObserver {
            NotificationCenter.default.removeObserver(observer)
            windowBecameKeyObserver = nil
        }

        guard let window = floatingWindow else { return }

        // Observe when window becomes key - this is when it can accept keyboard input
        windowBecameKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: window,
            queue: .main
        ) { [weak self, weak window] _ in
            Task { @MainActor in
                guard let self = self, let window = window else { return }

                // Remove observer after first trigger
                if let observer = self.windowBecameKeyObserver {
                    NotificationCenter.default.removeObserver(observer)
                    self.windowBecameKeyObserver = nil
                }

                // Find and focus the text view
                self.focusTextViewInWindow(window)
            }
        }

        // If window is already key, focus immediately
        if window.isKeyWindow {
            if let observer = windowBecameKeyObserver {
                NotificationCenter.default.removeObserver(observer)
                windowBecameKeyObserver = nil
            }
            focusTextViewInWindow(window)
        }
    }

    /// Find NSTextView in window and make it first responder
    private func focusTextViewInWindow(_ window: NSWindow, attempt: Int = 0) {
        guard let contentView = window.contentView else { return }

        // Recursively find NSTextView
        func findTextView(in view: NSView) -> NSTextView? {
            if let textView = view as? NSTextView {
                return textView
            }
            for subview in view.subviews {
                if let found = findTextView(in: subview) {
                    return found
                }
            }
            return nil
        }

        if let textView = findTextView(in: contentView) {
            window.makeFirstResponder(textView)
        } else if attempt < 8 {
            // Retry if text view not found yet (SwiftUI might still be setting up)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) { [weak self, weak window] in
                guard let window = window else { return }
                self?.focusTextViewInWindow(window, attempt: attempt + 1)
            }
        }
    }

    /// Set up observer to handle window close and stop STT/TTS if active
    private func setupWindowCloseObserver() {
        // Remove any existing observer
        if let observer = windowWillCloseObserver {
            NotificationCenter.default.removeObserver(observer)
            windowWillCloseObserver = nil
        }

        guard let window = floatingWindow else { return }

        // Observe when window will close - stop any active STT/TTS processing
        windowWillCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { [weak self, weak window] _ in
            Task { @MainActor in
                if let window { ActivationPolicyCoordinator.shared.windowDidHide(window) }
                guard let self = self, self.floatingWindow === window else { return }

                // Stop STT recording if active
                if let onCancel = self.storedOnCancel {
                    onCancel()
                    self.storedOnCancel = nil
                }

                // Stop TTS playback if active
                if let onClose = self.storedOnClose {
                    onClose()
                    self.storedOnClose = nil
                }

                // Additional safety: directly stop via AppState
                if let appState = self.currentAppState {
                    if appState.isRecording {
                        appState.cancelRecording()
                    }
                    if appState.ttsState == .speaking || appState.ttsState == .loading {
                        appState.stopTTS()
                    }
                }
                self.currentAppState = nil
            }
        }
    }

    /// Set up keyboard event monitor to handle Cmd+W for closing panels
    private func setupKeyboardEventMonitor() {
        // Remove any existing monitor
        removeKeyboardEventMonitor()

        keyboardEventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }

            // Check for Cmd+W (keyCode 13 = 'w')
            if event.modifierFlags.contains(.command) && event.keyCode == 13 {
                // Only handle if our window is key
                if self.floatingWindow?.isKeyWindow == true {
                    self.closePanel()
                    return nil  // Consume the event
                }
            }

            return event
        }
    }

    /// Remove the keyboard event monitor
    private func removeKeyboardEventMonitor() {
        if let monitor = keyboardEventMonitor {
            NSEvent.removeMonitor(monitor)
            keyboardEventMonitor = nil
        }
    }

    /// Close the panel and stop any active STT/TTS processing
    func closePanel() {
        // Stop STT recording if active
        if let onCancel = storedOnCancel {
            onCancel()
        }

        // Stop TTS playback if active
        if let onClose = storedOnClose {
            onClose()
        }

        // Additional safety: directly stop via AppState
        if let appState = currentAppState {
            if appState.isRecording {
                appState.cancelRecording()
            }
            if appState.ttsState == .speaking || appState.ttsState == .loading {
                appState.stopTTS()
            }
        }

        // Hide the window
        hideFloatingWindow()
    }

    /// Bring the floating window to the front
    func bringToFront() {
        guard let window = floatingWindow else { return }

        // Ensure we're a regular app so we can become key
        if let window = floatingWindow { ActivationPolicyCoordinator.shared.windowWillShow(window) }

        window.level = WindowLevelCoordinator.shared.speechPanelLevel()

        // Bring window to front
        orderFront()

        // Activate app
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Temporarily hide the floating window (for showing save panels, etc.)
    func temporarilyHideWindow() {
        floatingWindow?.orderOut(nil)
        if let window = floatingWindow { ActivationPolicyCoordinator.shared.windowDidHide(window) }
    }

    /// Restore the floating window after temporarily hiding it
    func restoreWindow() {
        if let window = floatingWindow { ActivationPolicyCoordinator.shared.windowWillShow(window) }
        orderFront()
        NSApp.activate(ignoringOtherApps: true)
    }

    func hideFloatingWindow(skipActivation: Bool = false) {
        // Save window frame before closing for sharing between STT/TTS
        saveWindowFrame()

        // Clean up observers
        if let observer = windowBecameKeyObserver {
            NotificationCenter.default.removeObserver(observer)
            windowBecameKeyObserver = nil
        }
        if let observer = windowWillCloseObserver {
            NotificationCenter.default.removeObserver(observer)
            windowWillCloseObserver = nil
        }

        // Remove keyboard event monitor
        removeKeyboardEventMonitor()

        // Clear stored callbacks (already handled or not needed)
        storedOnCancel = nil
        storedOnClose = nil
        currentAppState = nil

        floatingWindow?.orderOut(nil)
        isVisible = false

        // Restore focus to the previous app (unless we already activated a selected window)
        if !skipActivation, let previousApp = previousApp {
            previousApp.activate(options: [])
        }
        self.previousApp = nil
        self.availableWindows = []
        self.selectedWindow = nil

        if let window = floatingWindow { ActivationPolicyCoordinator.shared.windowDidHide(window) }
    }

    /// The app that owns the selected window, or the one that was in front before the panel.
    var pasteTarget: NSRunningApplication? {
        let app = selectedWindow.map { NSRunningApplication(processIdentifier: $0.ownerPID) } ?? previousApp
        return app?.processIdentifier == getpid() ? nil : app
    }

    /// Activate the selected window and return success status
    func activateSelectedWindow() -> Bool {
        guard let window = selectedWindow else {
            // Fall back to previous app (.activateIgnoringOtherApps is deprecated
            // and a no-op since macOS 14)
            if let previousApp = previousApp {
                return previousApp.activate(options: [])
            }
            return false
        }
        return WindowService.shared.activateWindow(window)
    }
}
