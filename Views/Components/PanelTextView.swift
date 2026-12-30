import SwiftUI

/// Shared reference holder for panel text views (used for spell check triggering)
/// Since TTS and STT panels are mutually exclusive, only one text view is active at a time
class PanelTextViewHolder {
    static var shared = PanelTextViewHolder()
    weak var textView: FocusableTextView?

    private init() {}

    func triggerSpellCheck() {
        guard let textView else { return }

        // Make the text view first responder
        textView.window?.makeFirstResponder(textView)

        // Check spelling from beginning
        textView.checkSpellingFromBeginning()
    }
}

/// Custom NSTextView subclass for TTS input
/// Notification posted when an audio file is dropped onto the text view
extension Notification.Name {
    static let audioFileDropped = Notification.Name("audioFileDropped")
}

class FocusableTextView: NSTextView {
    // Focus is handled by FloatingWindowManager via didBecomeKeyNotification

    /// Whether this text view should handle audio file drops (for STT panel)
    var handlesAudioFileDrop: Bool = false

    /// Supported audio extensions for file drop
    private let audioExtensions = AudioFileSupport.extensions

    var handlesTextFileDrop = false

    static func fileURLs(in pasteboard: NSPasteboard) -> [URL] {
        pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    func textFileDragOperation(_ sender: NSDraggingInfo) -> NSDragOperation? {
        guard handlesTextFileDrop, !Self.fileURLs(in: sender.draggingPasteboard).isEmpty else { return nil }
        return isEditable ? .copy : []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        textFileDragOperation(sender) ?? super.draggingEntered(sender)
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        textFileDragOperation(sender) ?? super.draggingUpdated(sender)
    }

    /// Returns nil for non-file drags so ordinary text dragging keeps AppKit behavior.
    func importTextFiles(_ sender: NSDraggingInfo) -> Bool? {
        let urls = Self.fileURLs(in: sender.draggingPasteboard)
        guard handlesTextFileDrop, !urls.isEmpty else { return nil }
        guard isEditable else { return false }
        let point = convert(sender.draggingLocation, from: nil)
        let index = characterIndexForInsertion(at: point)
        do {
            try insertTextFiles(urls, at: index)
            return true
        } catch {
            let alert = NSAlert()
            alert.messageText = NSLocalizedString("Could Not Import Text", comment: "Text file import error")
            alert.informativeText = error.localizedDescription
            if let window { alert.beginSheetModal(for: window) }
            else { alert.runModal() }
            return false
        }
    }

    func insertTextFiles(_ urls: [URL], at index: Int) throws {
        guard isEditable else { return }
        // Read all files before editing so a failed import cannot partially alter the text.
        let text = try urls.map { try TextFileImport.read($0) }.joined(separator: "\n")
        guard !text.isEmpty else { return }
        let insertion = min(max(0, index), (string as NSString).length)
        window?.makeFirstResponder(self)
        breakUndoCoalescing()
        insertText(text, replacementRange: NSRange(location: insertion, length: 0))
        breakUndoCoalescing()
    }

    /// The text selected here, or nil when nothing is selected or another window is the one in use.
    func selectionInUse(mainWindow: NSWindow? = NSApp.mainWindow) -> String? {
        guard let window, window === mainWindow else { return nil }
        let text = (string as NSString).substring(with: selectedRange())
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    /// Replaces everything as one edit, so Undo brings the previous text back.
    func replaceAllText(with text: String) {
        isEditable = true
        window?.makeFirstResponder(self)
        breakUndoCoalescing()
        insertText(text, replacementRange: NSRange(location: 0, length: (string as NSString).length))
        breakUndoCoalescing()
        setSelectedRange(NSRange(location: 0, length: 0))
        scrollRangeToVisible(NSRange(location: 0, length: 0))
    }

    // MARK: - Drag and Drop

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let result = importTextFiles(sender) { return result }
        // Check if we should handle audio file drops
        guard handlesAudioFileDrop else {
            return super.performDragOperation(sender)
        }

        let pasteboard = sender.draggingPasteboard

        // Try to get file URLs from the pasteboard
        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [
            .urlReadingFileURLsOnly: true
        ]) as? [URL] {
            for url in fileURLs {
                let ext = url.pathExtension.lowercased()
                if audioExtensions.contains(ext) {
                    // It's an audio file - post notification and handle the drop
                    dprint("FocusableTextView: Audio file dropped: \(url.path)")

                    NotificationCenter.default.post(
                        name: .audioFileDropped,
                        object: url
                    )
                    return true  // We handled the drop
                }
            }
        }

        // Not an audio file or no file URL - let default behavior handle it
        return super.performDragOperation(sender)
    }

    override func didChangeText() {
        super.didChangeText()

        // Check if spelling panel is visible and if there are no more errors
        let spellingPanel = NSSpellChecker.shared.spellingPanel
        if spellingPanel.isVisible {
            let spellChecker = NSSpellChecker.shared
            let misspelledRange = spellChecker.checkSpelling(of: string, startingAt: 0)

            if misspelledRange.location == NSNotFound {
                // No more spelling errors - close the panel
                spellingPanel.orderOut(nil)
                dprint("FocusableTextView: No more spelling errors, closed panel automatically")

            }
        }
    }

    /// Check spelling from the beginning of the document and show the spelling panel
    func checkSpellingFromBeginning() {
        // Move cursor to beginning to ensure we check the entire document
        setSelectedRange(NSRange(location: 0, length: 0))

        // Use NSSpellChecker to find the first misspelled word
        let spellChecker = NSSpellChecker.shared
        let misspelledRange = spellChecker.checkSpelling(of: string, startingAt: 0)
        dprint("SpellCheck: text length = \(string.count), misspelledRange = \(misspelledRange)")


        if misspelledRange.location != NSNotFound {
            // Select the misspelled word
            setSelectedRange(misspelledRange)
            scrollRangeToVisible(misspelledRange)

            // Show the spelling panel
            showGuessPanel(nil)
        } else {
            dprint("SpellCheck: No errors found, closing panel and showing toast")


            // No spelling errors found - close the spelling panel if open
            let spellingPanel = NSSpellChecker.shared.spellingPanel
            spellingPanel.orderOut(nil)
            dprint("SpellCheck: Spelling panel closed, isVisible = \(spellingPanel.isVisible)")


            // Show a brief alert instead of toast (for better visibility)
            let alert = NSAlert()
            alert.messageText = NSLocalizedString("Spell Check Complete", comment: "Spell check alert title")
            alert.informativeText = NSLocalizedString("No spelling errors found.", comment: "Spell check alert message")
            alert.alertStyle = .informational
            alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))
            if let parentWindow = window {
                alert.beginSheetModal(for: parentWindow)
            } else {
                alert.runModal()
            }
        }
    }
}

/// NSTextView wrapper that allows scrolling even when not editable
struct ScrollableTextView: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool
    var showReplacementHighlights: Bool = true
    var fontSize: CGFloat = NSFont.systemFontSize
    var autoScrollToBottom: Bool = false  // Auto-scroll when text changes
    var forceTextUpdate: Bool = false  // Force text update even if text view has focus
    var handlesAudioFileDrop: Bool = false  // Whether to intercept audio file drops (for STT panel)
    var handlesTextFileDrop: Bool = false

    /// Space around the text; a placeholder starts where the text does.
    static let textInset = NSSize(width: 13, height: 14)

    static let lineSpacing: CGFloat = 6
    private static let paragraphStyle: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineSpacing
        return style
    }()

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        let textView = FocusableTextView()

        textView.isEditable = isEditable
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.font = NSFont.systemFont(ofSize: fontSize)
        textView.defaultParagraphStyle = Self.paragraphStyle
        textView.typingAttributes[.paragraphStyle] = Self.paragraphStyle
        textView.backgroundColor = Palette.cardNS
        textView.textContainerInset = Self.textInset
        textView.isRichText = false
        textView.delegate = context.coordinator
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.handlesAudioFileDrop = handlesAudioFileDrop
        textView.handlesTextFileDrop = handlesTextFileDrop
        if handlesTextFileDrop { textView.registerForDraggedTypes([.fileURL]) }
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false

        // Support RTL languages (Arabic, Hebrew, etc.) - auto-detect from content
        textView.baseWritingDirection = .natural

        // Enable spell checking
        textView.isContinuousSpellCheckingEnabled = true
        textView.isGrammarCheckingEnabled = true

        // Enable vertical scrolling
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true

        scrollView.documentView = textView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.borderType = .noBorder
        scrollView.backgroundColor = Palette.cardNS

        context.coordinator.textView = textView
        context.coordinator.fontSize = fontSize

        // Register with shared holder for spell check access
        PanelTextViewHolder.shared.textView = textView

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? FocusableTextView else { return }

        // Update editable state
        textView.isEditable = isEditable

        // Update font size if changed
        let currentFontSize = context.coordinator.fontSize
        if currentFontSize != fontSize {
            textView.font = NSFont.systemFont(ofSize: fontSize)
            context.coordinator.fontSize = fontSize
        }

        // Update text only if it changed externally (not from user editing)
        // Check if the text view has focus - if so, don't overwrite user edits
        // Exceptions:
        // - Always allow clearing text (text.isEmpty)
        // - Always allow updates when not editable (e.g., during STT recording)
        // - Always allow updates when forceTextUpdate is true (e.g., hotkey text capture)
        let isFirstResponder = textView.window?.firstResponder === textView
        let textChanged = textView.string != text
        let shouldUpdate = textChanged && (!isFirstResponder || text.isEmpty || !isEditable || forceTextUpdate)

        if shouldUpdate {
            let selectedRanges = textView.selectedRanges
            textView.string = text
            textView.selectedRanges = selectedRanges

            // Auto-scroll to bottom if enabled
            if autoScrollToBottom {
                textView.scrollToEndOfDocument(nil)
            }

            // Apply text styling with replacement highlights only when text is externally set
            applyTextStyling(to: textView)
        }
    }

    /// Apply text styling with replacement highlights
    private func applyTextStyling(to textView: NSTextView) {
        guard let textStorage = textView.textStorage else { return }

        let currentText = textView.string
        let attrString = NSMutableAttributedString(string: currentText)
        let fullRange = NSRange(location: 0, length: attrString.length)
        attrString.addAttribute(.foregroundColor, value: NSColor.textColor, range: fullRange)
        attrString.addAttribute(.backgroundColor, value: NSColor.clear, range: fullRange)
        attrString.addAttribute(.font, value: NSFont.systemFont(ofSize: fontSize), range: fullRange)

        attrString.addAttribute(.paragraphStyle, value: Self.paragraphStyle, range: fullRange)

        // Apply replacement highlights (underline + tooltip)
        if showReplacementHighlights {
            applyReplacementHighlights(to: attrString)
        }

        // Preserve selection
        let selectedRanges = textView.selectedRanges
        textStorage.setAttributedString(attrString)
        textView.selectedRanges = selectedRanges
    }

    /// Apply underline and tooltip for text replacement matches
    private func applyReplacementHighlights(to attrString: NSMutableAttributedString) {
        let matches = TextReplacementService.shared.findMatches(in: attrString.string)

        for match in matches {
            guard match.range.location + match.range.length <= attrString.length else { continue }

            // Add dotted underline
            attrString.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: match.range)
            attrString.addAttribute(.underlineColor, value: NSColor.systemOrange, range: match.range)

            // Add tooltip showing replacement
            let tooltipText = "\(match.originalText) → \(match.replacementText)"
            attrString.addAttribute(.toolTip, value: tooltipText, range: match.range)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: ScrollableTextView
        weak var textView: NSTextView?
        var fontSize: CGFloat = NSFont.systemFontSize

        init(_ parent: ScrollableTextView) {
            self.parent = parent
            self.fontSize = parent.fontSize
            super.init()
            for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
                NotificationCenter.default.addObserver(self, selector: #selector(undoDidChangeText), name: name, object: nil)
            }
        }

        /// A text view does not report changes made by undoing a replacement.
        @objc private func undoDidChangeText(_ notification: Notification) {
            guard let textView, notification.object as? UndoManager === textView.undoManager,
                  parent.text != textView.string else { return }
            parent.text = textView.string
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
        }
    }
}
