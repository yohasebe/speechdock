import AppKit
import AVFoundation
import ApplicationServices
import ScreenCaptureKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    var hotKeyService: HotKeyService?
    private var screenObserver: NSObjectProtocol?
    /// Flag set by explicit "Quit SpeechDock" menu action to bypass panel-close-first behavior
    var isExplicitQuit = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // The unit-test host shares the app's bundle ID, preferences and temporary
        // folder with a running development copy, so it starts nothing: no duplicate
        // alert, menu bar item, hotkeys, cleanup or permission requests.
        guard !RuntimeContext.isUnitTestHost else { return }

        // Check for duplicate instances
        if isAnotherInstanceRunning() {
            showDuplicateInstanceAlert()
            NSApp.terminate(nil)
            return
        }

        // Set as accessory app (no dock icon)
        ActivationPolicyCoordinator.shared.updatePolicy()

        // Let Settings come in front of the floating speech panels while it is in use
        WindowLevelCoordinator.shared.startObserving()

        screenObserver = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                                               object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                for window in NSApp.windows where ["speechPanel", "subtitle", "quickMic"].contains(window.identifier?.rawValue ?? "") {
                    WindowPlacement.fit(window)
                }
            }
        }

        // Clean up stale temporary files from previous sessions
        cleanupStaleTempFiles()

        // Clean up expired TTS voice caches
        Task { @MainActor in
            TTSVoiceCache.shared.cleanupExpiredCaches()
        }

        // Preload macOS system voices at startup so the first TTS panel open finds
        // a warm cache instead of blocking on AVSpeechSynthesisVoice.speechVoices().
        //
        // NOTE: We intentionally run this on the main actor rather than on a
        // detached background task. `AVSpeechSynthesisVoice.speechVoices()` does
        // not document thread-safety guarantees, so calling it from any thread
        // other than main is an unverified assumption. Running on main with a
        // ~1 second delay means the (200-400ms) enumeration happens while the
        // UI is idle, which is effectively invisible to the user, at the cost
        // of being strictly safe.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)  // 1.0s
            let needsPreload = TTSVoiceCache.shared.isCacheExpired(for: .macOS)
                || (TTSVoiceCache.shared.getCachedVoices(for: .macOS)?.isEmpty ?? true)
            guard needsPreload else { return }
            let voices = MacOSTTS.fetchSystemVoicesForPreload()
            TTSVoiceCache.shared.cacheVoices(voices, for: .macOS)
            dprint("TTSVoiceCache: Preloaded \(voices.count) macOS voices at startup")
        }

        // Preload audio output devices so the TTS panel's output picker doesn't
        // block on Core Audio enumeration the first time it appears.
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)  // 1.2s (after voice preload)
            _ = AudioOutputManager.shared.availableOutputDevices()
            dprint("AudioOutputManager: Preloaded output devices at startup")
        }

        // Initialize and register hotkey service immediately
        hotKeyService = HotKeyService()

        // Setup status bar and hotkey with AppState on main actor
        Task { @MainActor in
            // Setup status bar manager (must be done here, not in SpeechDockApp.init)
            StatusBarManager.shared.setup(appState: AppState.shared)

            AppState.shared.setupHotKey(self.hotKeyService!)
            // Follows the frontmost app from launch, so that the first dictation knows where to paste.
            _ = FloatingMicButtonManager.shared

            // Mark app as initialized - AppleScript commands can now execute
            AppState.shared.isInitialized = true

        }

        // Check permissions on first launch
        checkRequiredPermissions()
    }

    /// Check if another instance of SpeechDock is already running
    private func isAnotherInstanceRunning() -> Bool {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let bundleIdentifier = Bundle.main.bundleIdentifier ?? "SpeechDock"

        let runningApps = NSWorkspace.shared.runningApplications
        for app in runningApps {
            if app.bundleIdentifier == bundleIdentifier && app.processIdentifier != currentPID {
                return true
            }
        }

        // Also check by process name for command-line execution
        let processName = ProcessInfo.processInfo.processName
        for app in runningApps {
            if app.localizedName == processName && app.processIdentifier != currentPID {
                return true
            }
        }

        return false
    }

    /// Show alert when duplicate instance is detected
    private func showDuplicateInstanceAlert() {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("SpeechDock is already running", comment: "Duplicate instance alert title")
        alert.informativeText = NSLocalizedString("Another instance of SpeechDock is already running. Please use the existing instance from the menu bar.", comment: "Duplicate instance alert message")
        alert.alertStyle = .warning
        alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))
        alert.runModal()
    }

    /// Handle termination request - for menubar apps, ⌘Q should close panels, not quit
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Detect ⌘Q keyboard shortcut — close panels instead of quitting (menu bar app behavior)
        if !isExplicitQuit,
           let event = NSApp.currentEvent,
           event.type == .keyDown,
           event.modifierFlags.contains(.command),
           event.charactersIgnoringModifiers == "q" {
            return MainActor.assumeIsolated {
                let appState = AppState.shared

                // Clean up any active recordings
                appState.cancelRecording()

                // Stop TTS if active
                if appState.ttsState == .speaking || appState.ttsState == .loading {
                    appState.stopTTS()
                }

                // Close all visible panels/windows
                appState.floatingWindowManager.hideFloatingWindow()
                SubtitleOverlayManager.shared.hide()
                WindowManager.shared.closeSettingsWindow()
                PermissionSetupController.shared.dismiss()

                return .terminateCancel
            }
        }

        // Explicit quit (Quit button or app menu) — allow termination with cleanup
        return MainActor.assumeIsolated {
            let appState = AppState.shared
            appState.cancelRecording()
            if appState.ttsState == .speaking || appState.ttsState == .loading {
                appState.stopTTS()
            }
            return .terminateNow
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard !RuntimeContext.isUnitTestHost else { return }
        hotKeyService?.unregisterAllHotKeys()

        // Clean up all SpeechDock temp files on termination
        cleanupAllTempFiles()
    }

    /// Prevent app from terminating when last window is closed (menu bar app)
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    /// Clean up all SpeechDock temporary files (called on app termination)
    private func cleanupAllTempFiles() {
        let tempDir = FileManager.default.temporaryDirectory
        let fileManager = FileManager.default

        do {
            let contents = try fileManager.contentsOfDirectory(
                at: tempDir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )

            for fileURL in contents {
                let filename = fileURL.lastPathComponent

                // Only clean up SpeechDock temp files (tts_* and stt_*)
                if filename.hasPrefix("tts_") || filename.hasPrefix("stt_") {
                    try? fileManager.removeItem(at: fileURL)
                }
            }
        } catch {
            // Ignore errors during termination cleanup
        }
    }

    /// Clean up stale temporary files from previous sessions
    /// Removes tts_* and stt_* files older than 1 hour from the temp directory
    private func cleanupStaleTempFiles() {
        let tempDir = FileManager.default.temporaryDirectory
        let fileManager = FileManager.default
        let oneHourAgo = Date().addingTimeInterval(-3600)

        do {
            let contents = try fileManager.contentsOfDirectory(
                at: tempDir,
                includingPropertiesForKeys: [.creationDateKey],
                options: [.skipsHiddenFiles]
            )

            for fileURL in contents {
                let filename = fileURL.lastPathComponent

                // Only clean up SpeechDock temp files (tts_* and stt_*)
                guard filename.hasPrefix("tts_") || filename.hasPrefix("stt_") else {
                    continue
                }

                // Check file age
                if let attrs = try? fileURL.resourceValues(forKeys: [.creationDateKey]),
                   let creationDate = attrs.creationDate,
                   creationDate < oneHourAgo {
                    try? fileManager.removeItem(at: fileURL)
                    dprint("Cleaned up stale temp file: \(filename)")

                }
            }
        } catch {
            dprint("Failed to clean up temp files: \(error)")

        }
    }

    /// Offer setup once without requesting microphone access at launch.
    private func checkRequiredPermissions() {
        Task { @MainActor in
            let permissions = PermissionService.shared
            permissions.refreshAllPermissions()
            if permissions.shouldShowSetupOnLaunch {
                PermissionSetupController.shared.show()
            } else if permissions.allGranted {
                permissions.completeSetup()
            }
        }
    }
}
