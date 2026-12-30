import AppKit
import SwiftUI
import os.log

private let logger = Logger(subsystem: "com.speechdock", category: "FloatingMicHUD")

/// A small HUD panel that shows transcription text in real-time
/// Draggable and semi-transparent like the command palette
@MainActor
final class FloatingMicTextHUD {
    static let shared = FloatingMicTextHUD()

    private var hudWindow: NSWindow?

    private let hudWidth: CGFloat = FloatingMicConstants.hudWidth
    private let hudHeight: CGFloat = FloatingMicConstants.hudHeight
    private let cornerRadius: CGFloat = 12

    /// Starting window position for drag
    private var dragStartOrigin: CGPoint?
    /// Starting mouse position for drag
    private var dragStartMouseLocation: CGPoint?

    private let positionKey = FloatingMicConstants.hudPositionKey

    /// Auto-dismiss timer for the error HUD, cancelled if the HUD is replaced
    /// or hidden first so a stale task can never close a newer HUD.
    private var autoHideTask: Task<Void, Never>?

    /// True while the HUD is showing an error instead of transcription text
    private(set) var isShowingError = false

    /// How long an error stays on screen before dismissing itself
    private let errorDisplayDuration: TimeInterval = 5

    private init() {}

    // MARK: - Show/Hide

    var isVisible: Bool {
        hudWindow != nil
    }

    func show(near buttonFrame: NSRect) {
        // An error HUD may still be on screen from a previous attempt; replace
        // it so starting a new recording always shows the transcription HUD.
        if isShowingError {
            hide()
        }
        guard hudWindow == nil else { return }

        // Use saved position or default to above the button
        let hudFrame = savedFrameOrDefault(near: buttonFrame)

        let window = NSPanel(
            contentRect: hudFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating + 1
        window.hasShadow = true
        window.collectionBehavior = ToolWindowPolicy.currentSpace
        window.isReleasedWhenClosed = false

        let contentView = FloatingMicTextHUDView(manager: self)
        window.contentView = NSHostingView(rootView: contentView)
        window.orderFrontRegardless()

        self.hudWindow = window
    }

    /// Show an error in place of the transcription HUD.
    ///
    /// Quick-mic recording has no panel to fall back on, so without this a
    /// failure (expired API key, inactive billing, lost connection) would just
    /// stop the mic silently with nothing explaining why. Auto-dismisses so it
    /// can never become stuck UI.
    func showError(_ message: String, near buttonFrame: NSRect) {
        // Replace whatever is on screen (recording HUD or an earlier error)
        hide()

        let hudFrame = savedFrameOrDefault(near: buttonFrame)

        let window = NSPanel(
            contentRect: hudFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .floating + 1
        window.hasShadow = true
        window.collectionBehavior = ToolWindowPolicy.currentSpace
        window.isReleasedWhenClosed = false

        let contentView = FloatingMicTextHUDView(manager: self, errorMessage: message)
        window.contentView = NSHostingView(rootView: contentView)
        window.orderFrontRegardless()

        self.hudWindow = window
        self.isShowingError = true

        logger.error("Showing STT error in HUD: \(message, privacy: .public)")

        autoHideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((self?.errorDisplayDuration ?? 5) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            // Only dismiss if we're still showing the same error HUD
            guard self?.isShowingError == true else { return }
            self?.hide()
        }
    }

    /// Close the HUD when a recording finishes, but leave an error on screen
    /// until it times out or a new recording replaces it
    func hideUnlessShowingError() {
        guard !isShowingError else { return }
        hide()
    }

    func hide() {
        autoHideTask?.cancel()
        autoHideTask = nil
        isShowingError = false
        saveWindowPosition()
        hudWindow?.orderOut(nil)
        hudWindow = nil
    }

    /// Update HUD position to stay near the button
    func updatePosition(near buttonFrame: NSRect) {
        guard let window = hudWindow else {
            #if DEBUG
            print("[FloatingMicHUD] updatePosition: hudWindow is nil")
            #endif
            return
        }

        // Calculate new position above the button
        let newFrame = calculateFrameNearButton(buttonFrame)
        #if DEBUG
        print("[FloatingMicHUD] updatePosition: moving HUD from \(window.frame) to \(newFrame)")
        #endif
        window.setFrame(newFrame, display: true, animate: false)

        // Clear saved position so next show() uses button-relative position
        UserDefaults.standard.removeObject(forKey: positionKey)
    }

    private func calculateFrameNearButton(_ buttonFrame: NSRect) -> NSRect {
        guard let screen = NSScreen.main else {
            return NSRect(x: buttonFrame.midX - hudWidth / 2, y: buttonFrame.maxY + 10, width: hudWidth, height: hudHeight)
        }

        let screenFrame = screen.visibleFrame
        let margin: CGFloat = 10

        // Try to position above the button
        var x = buttonFrame.midX - hudWidth / 2
        var y = buttonFrame.maxY + margin

        // If HUD would go above screen, position below the button
        if y + hudHeight > screenFrame.maxY {
            y = buttonFrame.minY - hudHeight - margin
        }

        // Clamp X to screen bounds
        x = max(screenFrame.minX + margin, min(x, screenFrame.maxX - hudWidth - margin))

        // Clamp Y to screen bounds
        y = max(screenFrame.minY + margin, min(y, screenFrame.maxY - hudHeight - margin))

        return NSRect(x: x, y: y, width: hudWidth, height: hudHeight)
    }

    // MARK: - Dragging

    func startDragging() {
        guard let window = hudWindow else { return }
        dragStartOrigin = window.frame.origin
        dragStartMouseLocation = NSEvent.mouseLocation
    }

    func continueDragging() {
        guard let window = hudWindow,
              let startOrigin = dragStartOrigin,
              let startMouse = dragStartMouseLocation else { return }

        let currentMouse = NSEvent.mouseLocation
        let deltaX = currentMouse.x - startMouse.x
        let deltaY = currentMouse.y - startMouse.y

        let newOrigin = CGPoint(
            x: startOrigin.x + deltaX,
            y: startOrigin.y + deltaY
        )

        window.setFrameOrigin(newOrigin)
    }

    func finishDragging() {
        dragStartOrigin = nil
        dragStartMouseLocation = nil
        saveWindowPosition()
    }

    // MARK: - Position Persistence

    private func saveWindowPosition() {
        guard let frame = hudWindow?.frame else { return }
        UserDefaults.standard.set(NSStringFromRect(frame), forKey: positionKey)
    }

    private func savedFrameOrDefault(near buttonFrame: NSRect) -> NSRect {
        // Try to use saved position
        if let frameString = UserDefaults.standard.string(forKey: positionKey) {
            let savedFrame = NSRectFromString(frameString)
            if savedFrame.width > 0 && savedFrame.height > 0 {
                // Validate position is on any connected screen
                let savedRect = NSRect(
                    x: savedFrame.origin.x,
                    y: savedFrame.origin.y,
                    width: hudWidth,
                    height: hudHeight
                )

                if let validatedRect = validatePositionOnConnectedScreens(savedRect) {
                    return validatedRect
                } else {
                    // Clear invalid saved position (screen was disconnected)
                    UserDefaults.standard.removeObject(forKey: positionKey)
                }
            }
        }

        // Default: position above the button
        let defaultFrame = NSRect(
            x: buttonFrame.midX - hudWidth / 2,
            y: buttonFrame.maxY + 10,
            width: hudWidth,
            height: hudHeight
        )

        return adjustFrameToScreen(defaultFrame)
    }

    /// Validates that a position is on a connected screen
    /// If the position is partially off-screen, it's adjusted to fit
    /// Returns nil if the position is completely off all screens
    private func validatePositionOnConnectedScreens(_ rect: NSRect) -> NSRect? {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return nil }

        // Check if the rect intersects with any connected screen
        for screen in screens {
            let screenFrame = screen.visibleFrame
            if screenFrame.intersects(rect) {
                // Adjust to keep within this screen's bounds
                var adjusted = rect
                let margin = FloatingMicConstants.positionMargin

                if adjusted.maxX > screenFrame.maxX {
                    adjusted.origin.x = screenFrame.maxX - adjusted.width - margin
                }
                if adjusted.minX < screenFrame.minX {
                    adjusted.origin.x = screenFrame.minX + margin
                }
                if adjusted.maxY > screenFrame.maxY {
                    adjusted.origin.y = screenFrame.maxY - adjusted.height - margin
                }
                if adjusted.minY < screenFrame.minY {
                    adjusted.origin.y = screenFrame.minY + margin
                }

                return adjusted
            }
        }

        // Position is not on any connected screen
        return nil
    }

    private func adjustFrameToScreen(_ frame: NSRect) -> NSRect {
        guard let screen = NSScreen.main else { return frame }

        var adjusted = frame
        let screenFrame = screen.visibleFrame

        // Keep within screen bounds
        if adjusted.maxX > screenFrame.maxX {
            adjusted.origin.x = screenFrame.maxX - adjusted.width - 10
        }
        if adjusted.minX < screenFrame.minX {
            adjusted.origin.x = screenFrame.minX + 10
        }
        if adjusted.maxY > screenFrame.maxY {
            adjusted.origin.y = screenFrame.maxY - adjusted.height - 10
        }
        if adjusted.minY < screenFrame.minY {
            adjusted.origin.y = screenFrame.minY + 10
        }

        return adjusted
    }
}

// MARK: - HUD View

struct FloatingMicTextHUDView: View {
    let manager: FloatingMicTextHUD
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When non-nil the HUD shows this error instead of transcription text
    var errorMessage: String?
    @State private var text: String = ""
    @State private var isDragging = false

    /// Height for each line of text
    private let lineHeight: CGFloat = FloatingMicConstants.hudLineHeight
    private let fontSize: CGFloat = FloatingMicConstants.hudFontSize
    private let maxLines: Int = FloatingMicConstants.hudMaxLines

    /// Shortcut display string
    private var shortcutString: String {
        AppState.shared.hotKeyService?.quickTranscriptionKeyCombo.displayString ?? "⌃⌥M"
    }

    /// Maximum height for the text area based on max lines
    private var maxTextHeight: CGFloat {
        lineHeight * CGFloat(maxLines)
    }

    var body: some View {
        Group {
            if let errorMessage {
                errorContent(errorMessage)
            } else {
                transcriptionContent
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12).fill(Palette.card)
        )
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.line) }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 3)
                .onChanged { _ in
                    if !isDragging {
                        isDragging = true
                        manager.startDragging()
                    }
                    manager.continueDragging()
                }
                .onEnded { _ in
                    manager.finishDragging()
                    isDragging = false
                }
        )
        .onReceive(NotificationCenter.default.publisher(for: FloatingMicConstants.transcriptionUpdatedNotification)) { notification in
            if let newText = notification.object as? String {
                text = newText
            }
        }
    }

    /// Error layout: the quick-mic path has no panel, so this is the only
    /// place the user learns why recording stopped.
    private func errorContent(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.recording)
                Text("Transcription failed")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            ScrollView(.vertical, showsIndicators: false) {
                Text(message)
                    .font(.system(size: fontSize))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: maxTextHeight)
        }
    }

    private var transcriptionContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header with recording indicator and stop shortcut
            HStack(spacing: 6) {
                if AppState.shared.isHearing {
                    RecordingWaveform(barCount: 18)
                } else {
                    ProgressView().controlSize(.small)
                    if let message = AppState.shared.recordingPreparationMessage { Text(message).foregroundStyle(.secondary) }
                    else {
                        Text(AppState.shared.isRecordingActive ? "Preparing the microphone..." : "Pasting...")
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if AppState.shared.isRecordingActive {
                    KeyCap(keys: shortcutString)
                    Button { FloatingMicButtonManager.shared.stopRecording() } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "stop.fill").font(.system(size: 10))
                            Text("Stop").font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .frame(height: 22)
                        .background(Palette.recording, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
            .font(.system(size: 12))

            // Scrollable transcription text area
            if text.isEmpty {
                // Kept in place while the microphone gets ready, so the text does not move
                Text("Speak now")
                    .font(.system(size: fontSize, weight: .medium))
                    .opacity(AppState.shared.isHearing ? 1 : 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        Text(text)
                            .font(.system(size: fontSize, weight: .medium))
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id("hudText")
                    }
                    .frame(maxHeight: maxTextHeight)
                    .onChange(of: text) { _, _ in
                        // Smooth scroll to bottom when text changes
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.1)) {
                            proxy.scrollTo("hudText", anchor: .bottom)
                        }
                    }
                    .onAppear {
                        // Initial scroll to bottom
                        proxy.scrollTo("hudText", anchor: .bottom)
                    }
                }
            }
        }
    }
}

// MARK: - Notification (for backward compatibility)

extension Notification.Name {
    static let floatingMicTranscriptionUpdated = FloatingMicConstants.transcriptionUpdatedNotification
}
