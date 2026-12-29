import AppKit

/// What became of a text to paste.
enum PasteResult {
    case pasted
    /// Left on the clipboard for the user to paste
    case copied
    case notCopied
}

final class ClipboardService {
    static let shared = ClipboardService()

    /// Lock to prevent concurrent clipboard operations
    private let clipboardLock = NSLock()

    /// Maximum time to wait for clipboard operations (seconds)
    private let maxWaitTime: TimeInterval = 0.5

    private init() {}

    /// Copies the text, or says that it could not be copied.
    @MainActor
    func copyToClipboard(_ text: String) -> Bool {
        if write(text) != nil { return true }
        ClipboardNotice.shared.show(.notCopied)
        return false
    }

    private var lastWrite: (text: String, count: Int)?

    /// Puts the text on the clipboard, unless this put it there already, and returns its
    /// change count, or nil when other apps keep replacing it.
    private func write(_ text: String) -> Int? {
        clipboardLock.lock()
        defer { clipboardLock.unlock() }

        let pasteboard = NSPasteboard.general
        if let lastWrite, lastWrite.text == text, lastWrite.count == pasteboard.changeCount { return lastWrite.count }
        for _ in 1...3 {
            let count = pasteboard.clearContents()
            if pasteboard.setString(text, forType: .string), pasteboard.changeCount == count {
                lastWrite = (text, count)
                return count
            }
        }
        return nil
    }

    /// Copy text and paste it to the frontmost application. With `expectedApp`, the text is
    /// only copied when that app does not come to the front.
    @discardableResult
    func copyAndPaste(_ text: String, into expectedApp: NSRunningApplication? = nil) async -> PasteResult {
        // Allow for the app's activation; text never goes to another app.
        if let expectedApp {
            for _ in 0..<10 where await !Self.isFrontmost(expectedApp.processIdentifier) {
                try? await Task.sleep(for: .milliseconds(150))
            }
        }

        let written = await MainActor.run { write(text) }
        guard let written else {
            await MainActor.run { ClipboardNotice.shared.show(.notCopied) }
            return .notCopied
        }

        let canInsert = await MainActor.run { PermissionService.shared.ensureAccess(for: .textInsertion) }
        guard canInsert else {
            await MainActor.run { ClipboardNotice.shared.show(.notAllowed) }
            return .copied
        }

        let target = await MainActor.run { NSWorkspace.shared.frontmostApplication }
        if let expectedApp, target?.processIdentifier != expectedApp.processIdentifier {
            await MainActor.run { ClipboardNotice.shared.show(.otherApp) }
            return .copied
        }
        if let target, target.processIdentifier != getpid(), !AppControlAccess.allows(target) {
            await MainActor.run {
                ClipboardNotice.shared.show(.notAllowed)
                AppControlAccess.request(for: target)
            }
            return .copied
        }
        let targetPID = target?.processIdentifier
        let verification = await MainActor.run { PasteVerification.capture(inserting: text) }

        // Short delay to allow clipboard to stabilize before pasting
        try? await Task.sleep(nanoseconds: 50_000_000) // 50ms

        // Perform paste using CGEvent (more reliable, no System Events permission required)
        let failure: PasteResult? = await MainActor.run {
            guard let targetPID, targetPID != getpid(), Self.isFrontmost(targetPID) else {
                ClipboardNotice.shared.show(.otherApp)
                return .copied
            }
            // Something copied since then must not be pasted in place of the text
            guard NSPasteboard.general.changeCount == written || write(text) != nil else {
                ClipboardNotice.shared.show(.notCopied)
                return .notCopied
            }
            simulatePasteWithCGEvent()
            return nil
        }
        if let failure { return failure }
        try? await Task.sleep(nanoseconds: 200_000_000)
        return await MainActor.run {
            if verification?.isConfirmed == true { return .pasted }
            ClipboardNotice.shared.show()
            return .copied
        }
    }

    /// Leaves the text on the clipboard and says that the app to paste into is unknown.
    @MainActor
    func copyWithoutTarget(_ text: String) -> PasteResult {
        guard copyToClipboard(text) else { return .notCopied }
        ClipboardNotice.shared.show(.unknownApp)
        return .copied
    }

    @MainActor
    private static func isFrontmost(_ pid: pid_t) -> Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
    }

    /// Simulate Cmd+V using CGEvent (no System Events permission required)
    private func simulatePasteWithCGEvent() {
        // Key code for 'V' is 9
        let keyCodeV: CGKeyCode = 9

        let source = CGEventSource(stateID: .hidSystemState)

        // Create key down event with Command modifier
        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCodeV, keyDown: true) else {
            dprint("ClipboardService: Failed to create key down event")

            return
        }
        keyDown.flags = .maskCommand

        // Create key up event with Command modifier
        guard let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCodeV, keyDown: false) else {
            dprint("ClipboardService: Failed to create key up event")

            return
        }
        keyUp.flags = .maskCommand

        // Post events to the HID system
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        dprint("ClipboardService: Sent Cmd+V via CGEvent")

    }

    // MARK: - Clipboard State Preservation

    /// Represents saved clipboard state for restoration
    struct ClipboardState {
        let changeCount: Int
        let items: [NSPasteboardItem]

        init(pasteboard: NSPasteboard) {
            self.changeCount = pasteboard.changeCount
            // Deep copy pasteboard items to preserve their content
            self.items = pasteboard.pasteboardItems?.compactMap { item -> NSPasteboardItem? in
                let newItem = NSPasteboardItem()
                for type in item.types {
                    if let data = item.data(forType: type) {
                        newItem.setData(data, forType: type)
                    }
                }
                return newItem.types.isEmpty ? nil : newItem
            } ?? []
        }
    }

    /// Save current clipboard state
    func saveClipboardState() -> ClipboardState {
        clipboardLock.lock()
        defer { clipboardLock.unlock() }
        return ClipboardState(pasteboard: NSPasteboard.general)
    }

    /// Restore clipboard state if it hasn't been modified by another app
    /// Returns true if restoration was performed, false if clipboard was modified externally
    @discardableResult
    func restoreClipboardState(_ state: ClipboardState) -> Bool {
        clipboardLock.lock()
        defer { clipboardLock.unlock() }

        let pasteboard = NSPasteboard.general

        // Check if clipboard was modified by another app since our operation
        // If changeCount increased by more than 1, another app wrote to clipboard
        let changesSinceOurOperation = pasteboard.changeCount - state.changeCount
        if changesSinceOurOperation > 2 {
            // Another app modified the clipboard, don't overwrite their content
            dprint("ClipboardService: Skipping restore - clipboard modified by another app (changes: \(changesSinceOurOperation))")

            return false
        }

        // Restore the original content
        pasteboard.clearContents()
        if !state.items.isEmpty {
            pasteboard.writeObjects(state.items)
        }

        return true
    }
}
