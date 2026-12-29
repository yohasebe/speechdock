import AppKit

/// Service for getting selected text from the frontmost application
final class TextSelectionService {
    static let shared = TextSelectionService()

    /// Maximum time to wait for copy operation (seconds)
    /// Chrome, LINE, and other apps may need more time due to multi-process architecture
    private let maxCopyWaitTime: Duration = .milliseconds(500)

    /// UTType for HTML content
    private let htmlType = NSPasteboard.PasteboardType.html

    private init() {}

    enum Selection: Equatable {
        case text(String)
        case none
        /// Another app came to the front; its text is not what the user meant.
        case otherAppInFront
    }

    /// The text selected in `app`, which has to be in front: copied, because that keeps the
    /// paragraphs, or read through accessibility when the app does not copy.
    ///
    /// Call this before opening a panel, since the app is activated. Once Copy is sent, it runs on even when
    /// the calling task is cancelled: the app still copies, and the clipboard has to be put back.
    @MainActor func selection(in app: NSRunningApplication) async -> Selection {
        let copy = Task { @MainActor in await copySelection(in: app) }
        return await withTaskCancellationHandler { await copy.value } onCancel: { copy.cancel() }
    }

    @MainActor private func copySelection(in app: NSRunningApplication) async -> Selection {
        guard app.processIdentifier != getpid() else { return .none }
        let pasteboard = NSPasteboard.general
        app.activate()
        await Self.pause(milliseconds: 50)
        guard !Task.isCancelled else { return .none }
        guard Self.isInFront(app) else { return .otherAppInFront }

        let clipboard = ClipboardService.shared.saveClipboardState()
        let changeCount = pasteboard.changeCount
        copySelectionWithCGEvent()
        let sent = ContinuousClock.now
        while pasteboard.changeCount == changeCount {
            // SpeechDock itself comes to the front when a recording opens its panel. The user may copy
            // there, so only the answer to the Copy just sent is waited for.
            let isLeft = Task.isCancelled || !Self.isInFront(app)
            guard ContinuousClock.now - sent < (isLeft ? .milliseconds(150) : maxCopyWaitTime) else { break }
            await Self.pause(milliseconds: 20)
            guard Self.isInFront(app) || NSRunningApplication.current.isActive else { return .otherAppInFront }
        }

        if pasteboard.changeCount != changeCount {
            // Apps write the formats one after another
            await Self.pause(milliseconds: 30)
            // A copy made in another app is the user's own: neither spoken nor replaced
            guard Self.isInFront(app) || NSRunningApplication.current.isActive else { return .otherAppInFront }
            let text = readBestTextFromPasteboard(pasteboard)
            ClipboardService.shared.restoreClipboardState(clipboard)
            if let text, !text.isEmpty { return .text(text) }
        }
        return getSelectedTextViaAccessibility(from: app).map(Selection.text) ?? .none
    }

    /// Waits the whole time, also in a cancelled task.
    private static func pause(milliseconds: Int) async {
        await Task.detached { try? await Task.sleep(for: .milliseconds(milliseconds)) }.value
    }

    private static func isInFront(_ app: NSRunningApplication) -> Bool {
        NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier
    }

    /// Read the best available text representation from the pasteboard.
    /// Picks whichever format best preserves paragraph breaks (blank lines):
    /// - If plain text already contains blank lines, use it directly
    ///   (TextEdit, Pages, Notes, and many native apps put structure-preserving plain text)
    /// - Otherwise try HTML with <br><br> injection (web browsers)
    /// - Otherwise try RTF via attributed string walk
    /// - Otherwise return plain text as last resort
    /// Returns nil if the pasteboard has no readable text.
    func readBestTextFromPasteboard(_ pasteboard: NSPasteboard = .general) -> String? {
        let plainText = pasteboard.string(forType: .string)

        // 1. If plain text already preserves paragraph structure (has blank lines),
        // use it directly — it's the most faithful representation.
        if let text = plainText, text.contains("\n\n") {
            return text
        }

        // 2. HTML (web browsers put structured HTML but often collapse plain text)
        if let htmlString = pasteboard.string(forType: htmlType),
           let converted = convertHTMLToFormattedText(htmlString),
           !converted.isEmpty {
            // Only use HTML result if it's at least as structured as plain text
            if converted.contains("\n\n") || plainText == nil || plainText?.isEmpty == true {
                return converted
            }
        }

        // 3. RTF (Word, Pages, Mail rich text)
        if let rtfData = pasteboard.data(forType: .rtf),
           let converted = convertRTFToFormattedText(rtfData),
           !converted.isEmpty {
            if converted.contains("\n\n") || plainText == nil || plainText?.isEmpty == true {
                return converted
            }
        }

        // 4. Fall back to plain text (even without blank lines)
        return plainText
    }

    /// Convert HTML string to formatted plain text preserving layout structure
    private func convertHTMLToFormattedText(_ html: String) -> String? {
        // NSAttributedString's HTML parser represents paragraph breaks as a single \n
        // in the output .string (the visual blank line is stored as paragraphSpacing
        // attribute, which we lose when converting to plain text). To preserve blank
        // lines between paragraphs, inject explicit <br><br> after each block-level
        // closing tag before parsing — these survive parsing as literal \n\n.
        let preprocessedHTML = injectParagraphBreaks(html)

        guard let data = preprocessedHTML.data(using: .utf8) else { return nil }

        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: String.Encoding.utf8.rawValue
        ]

        guard let attributedString = try? NSAttributedString(data: data, options: options, documentAttributes: nil) else {
            return nil
        }

        return cleanupAttributedStringText(attributedString)
    }

    /// Inject <br><br> after block-level closing tags to preserve paragraph boundaries
    /// through NSAttributedString's HTML parser, which otherwise collapses them to single \n.
    ///
    /// Note: List items (`<li>`, `<dt>`, `<dd>`) and table rows (`<tr>`) are NOT included
    /// — they should be separated by a single newline, not a blank line. Their enclosing
    /// containers (`<ul>`, `<ol>`, `<table>`) still get blank-line treatment.
    private func injectParagraphBreaks(_ html: String) -> String {
        let pattern = #"</(p|div|h[1-6]|blockquote|pre|article|section|header|footer|nav|aside|figure|figcaption|ul|ol|table)\s*>"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return html
        }
        let range = NSRange(html.startIndex..<html.endIndex, in: html)
        return regex.stringByReplacingMatches(
            in: html,
            options: [],
            range: range,
            withTemplate: "</$1><br><br>"
        )
    }

    /// Convert RTF data to formatted plain text preserving layout structure
    private func convertRTFToFormattedText(_ rtfData: Data) -> String? {
        // Use NSAttributedString to parse RTF
        let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
            .documentType: NSAttributedString.DocumentType.rtf
        ]

        guard let attributedString = try? NSAttributedString(data: rtfData, options: options, documentAttributes: nil) else {
            return nil
        }

        // RTF: walk the attributed string and use paragraph style to detect paragraph breaks.
        return attributedStringToTextPreservingParagraphs(attributedString)
    }

    /// Walk an NSAttributedString and emit plain text with \n\n at paragraph boundaries
    /// (detected via paragraphSpacing / paragraphSpacingBefore in the paragraph style).
    /// Used for RTF where we can't preprocess the source.
    private func attributedStringToTextPreservingParagraphs(_ attrStr: NSAttributedString) -> String? {
        let nsStr = attrStr.string as NSString
        guard nsStr.length > 0 else { return nil }

        var output = ""
        var paragraphStart = 0

        while paragraphStart < nsStr.length {
            let paragraphRange = nsStr.paragraphRange(for: NSRange(location: paragraphStart, length: 0))
            let paragraphText = nsStr.substring(with: paragraphRange)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            if !paragraphText.isEmpty {
                if !output.isEmpty {
                    // Check paragraph style to decide: blank line or single newline
                    let style = attrStr.attribute(.paragraphStyle, at: paragraphRange.location, effectiveRange: nil) as? NSParagraphStyle
                    let hasSpacing = (style?.paragraphSpacing ?? 0) > 0 || (style?.paragraphSpacingBefore ?? 0) > 0
                    output += hasSpacing ? "\n\n" : "\n"
                }
                output += paragraphText
            }

            paragraphStart = NSMaxRange(paragraphRange)
        }

        // Apply the same whitespace normalization as cleanupAttributedStringText
        var result = output.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
        result = result.replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    /// Clean up attributed string text while preserving layout structure
    private func cleanupAttributedStringText(_ attributedString: NSAttributedString) -> String? {
        // Get the plain text from attributed string (preserves line breaks from structure)
        var result = attributedString.string

        // Replace multiple spaces/tabs with single space (applies within lines)
        result = result.replacingOccurrences(of: "[ \\t]+", with: " ", options: .regularExpression)
        // Trim leading/trailing whitespace from each line.
        // This converts whitespace-only lines (e.g. from <p>&nbsp;</p>) to empty lines.
        result = result.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .joined(separator: "\n")
        // Collapse 3+ consecutive newlines to exactly 2 (one blank line between paragraphs).
        // Must run AFTER line trimming so that "whitespace-only lines" become true empties
        // and participate in the collapse.
        result = result.replacingOccurrences(of: "\\n{3,}", with: "\n\n", options: .regularExpression)
        // Trim overall leading/trailing whitespace
        result = result.trimmingCharacters(in: .whitespacesAndNewlines)

        return result.isEmpty ? nil : result
    }

    /// Simulate Cmd+C using CGEvent (no System Events permission required)
    private func copySelectionWithCGEvent() {
        // Key code for 'C' is 8
        let keyCodeC: CGKeyCode = 8

        let source = CGEventSource(stateID: .hidSystemState)

        // Create key down event with Command modifier
        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCodeC, keyDown: true) else {
            dprint("TextSelectionService: Failed to create key down event")

            return
        }
        keyDown.flags = .maskCommand

        // Create key up event with Command modifier
        guard let keyUp = CGEvent(keyboardEventSource: source, virtualKey: keyCodeC, keyDown: false) else {
            dprint("TextSelectionService: Failed to create key up event")

            return
        }
        keyUp.flags = .maskCommand

        // Post events to the HID system
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        dprint("TextSelectionService: Sent Cmd+C via CGEvent")

    }

    /// Alternative method using Accessibility API (requires accessibility permissions)
    /// - Parameter targetApp: The app to get selected text from (if nil, uses current frontmost)
    private func getSelectedTextViaAccessibility(from targetApp: NSRunningApplication? = nil) -> String? {
        guard let app = targetApp ?? NSWorkspace.shared.frontmostApplication else {
            dprint("TextSelectionService: No target application")

            return nil
        }
        dprint("TextSelectionService: Trying Accessibility API for \(app.localizedName ?? "unknown") (bundle: \(app.bundleIdentifier ?? "unknown"))")


        let appElement = AXUIElementCreateApplication(app.processIdentifier)

        var focusedElement: AnyObject?
        let focusResult = AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedElement)

        guard focusResult == .success,
              let element = focusedElement,
              CFGetTypeID(element) == AXUIElementGetTypeID() else {
            dprint("TextSelectionService: Accessibility API failed to get focused element (result: \(focusResult.rawValue))")

            return nil
        }

        // Safe cast after type verification
        let axElement = element as! AXUIElement
        var selectedText: AnyObject?
        let textResult = AXUIElementCopyAttributeValue(axElement, kAXSelectedTextAttribute as CFString, &selectedText)

        guard textResult == .success, let text = selectedText as? String else {
            dprint("TextSelectionService: Accessibility API failed to get selected text (result: \(textResult.rawValue))")

            return nil
        }

        return text.isEmpty ? nil : text
    }
}
