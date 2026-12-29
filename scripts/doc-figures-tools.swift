// The figures of the smaller tools, drawn with the parts of generate-doc-figures.swift.

import AppKit

let toolFigures: [Figure] = [
    ("quick-transcription", quickTranscription),
    ("translation-controls", translationControls),
    ("select-paste-target", selectPasteTarget),
    ("ocr-selection", ocrSelection),
    ("command-palette", commandPalette),
    ("shortcuts", shortcutsOverlay),
    ("file-transcription", fileTranscription),
]

/// Symbols these figures use besides the shared ones, on the same 16 × 16 grid.
let toolIcons: [String: String] = [
    "arrow.uturn.backward": #"<path d="M3 5.5h6.5a3.7 3.7 0 0 1 0 7.5H5.5M5.7 2.5L2.7 5.5l3 3" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "checkmark": #"<path d="M3.5 8.5l3 3 6-7" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "pointer": #"<path d="M3 1.5v11.5l3-2.8 2 4.3 2-.9-2-4.2h4.2z" fill="black" stroke="white" stroke-width="0.9" stroke-linejoin="round"/>"#,
]

// MARK: - Reading the app

/// A `static let` constant, as in `static let hudWidth: CGFloat = 320`.
func constantValue(_ name: String, in path: String) -> CGFloat {
    let text = source(path)
    let regex = try! NSRegularExpression(pattern: #"static let \#(name): \w+ = ([0-9.]+)"#)
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
          let value = Double(text[Range(match.range(at: 1), in: text)!]) else { fail("\(path) has no \(name)") }
    return CGFloat(value)
}

/// One panel shortcut of the shortcut list.
struct PanelShortcut {
    let name: String
    let shortcut: String
}

/// The panel shortcuts of one category, in ShortcutAction's order, with their
/// names and default shortcuts as Models/KeyboardShortcutSettings.swift defines them.
func panelShortcuts(_ strings: Strings, category: String) -> [PanelShortcut] {
    let path = "Models/KeyboardShortcutSettings.swift"
    let text = source(path)
    func block(after start: String, until end: String) -> String {
        guard let from = text.range(of: start), let to = text.range(of: end, range: from.upperBound..<text.endIndex) else { fail("\(path) has no \(start)") }
        return String(text[from.upperBound..<to.lowerBound])
    }
    func matches(_ pattern: String, in body: String) -> [[String]] {
        let regex = try! NSRegularExpression(pattern: pattern)
        return regex.matches(in: body, range: NSRange(body.startIndex..., in: body)).map { match in
            (1..<match.numberOfRanges).map { String(body[Range(match.range(at: $0), in: body)!]) }
        }
    }
    let cases = matches(#"case (\w+) = ""#, in: block(after: "enum ShortcutAction", until: "var displayName")).map { $0[0] }
    let names = Dictionary(uniqueKeysWithValues: matches(#"case \.(\w+): return NSLocalizedString\("([^"]+)""#, in: block(after: "var displayName", until: "var category")).map { ($0[0], $0[1]) })
    var categories: [String: String] = [:]
    for match in matches(#"case ([.\w, ]+):\s*return "([^"]+)""#, in: block(after: "var category", until: "var defaultShortcut")) {
        for name in match[0].split(separator: ",") { categories[name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ".", with: "")] = match[1] }
    }
    let defaults = Dictionary(uniqueKeysWithValues: matches(#"case \.(\w+):\s*(?://[^\n]*\s*)*return CustomShortcut\(([^\n]*)\)\n"#, in: block(after: "var defaultShortcut", until: "/// Manager for keyboard")).map { ($0[0], $0[1]) })
    let keyCodes = Dictionary(uniqueKeysWithValues: matches(#"case "(\w)": return (kVK_\w+)"#, in: text).map { ($0[0], $0[1]) })
    let keyNames = Dictionary(matches(#"case (kVK_\w+): return "([^"]+)""#, in: text).map { ($0[0], $0[1]) }) { first, _ in first }

    return cases.filter { categories[$0] == category }.map { action in
        guard let name = names[action], let arguments = defaults[action] else { fail("\(path) has no name or default for \(action)") }
        let code: String?
        if let key = matches(#"key: "(\w)""#, in: arguments).first?[0] {
            code = keyCodes[key]
        } else {
            code = matches(#"keyCode: (kVK_\w+)"#, in: arguments).first?[0]
        }
        guard let code, let key = keyNames[code] else { fail("\(path): cannot read the default of \(action)") }
        return PanelShortcut(name: strings.label(name, in: path), shortcut: modifierSymbols(arguments) + key)
    }
}

// MARK: - Drawing helpers

let monospaced = "ui-monospace, 'SF Mono', Menlo, monospace"

func monospacedWidth(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular) -> CGFloat {
    ceil(NSAttributedString(string: text, attributes: [.font: NSFont.monospacedSystemFont(ofSize: size, weight: weight)]).size().width)
}

/// Monospaced text whose line box is centered on `centerY`.
func monospacedText(_ svg: SVG, _ text: String, x: CGFloat, centerY: CGFloat, size: CGFloat, weight: Int = 400, color: String) {
    let font = NSFont.monospacedSystemFont(ofSize: size, weight: weight >= 500 ? .medium : .regular)
    let baseline = centerY + (font.ascender + font.descender) / 2
    svg.add(#"<text x="\#(f(x))" y="\#(f(baseline))" font-family="\#(monospaced)" font-size="\#(f(size))" font-weight="\#(weight)" fill="\#(color)">\#(xml(text))</text>"#)
}

/// A soft, abstract desktop behind a figure.
func desktop(_ svg: SVG, width: CGFloat, height: CGFloat) {
    svg.definitions.append(##"<linearGradient id="tool-desktop" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5d7fb4"/><stop offset="1" stop-color="#8aa3cc"/></linearGradient>"##)
    svg.rect(0, 0, width, height, radius: 0, fill: "url(#tool-desktop)")
}

// MARK: - Figures

/// The floating mic button while recording, with its transcription HUD above it.
func quickTranscription(_ strings: Strings) -> String {
    let constants = "Views/FloatingMicButton/FloatingMicButtonManager.swift"
    let hud = "Views/FloatingMicButton/FloatingMicTextHUD.swift"
    let buttonSize = constantValue("buttonSize", in: constants)
    let hudWidth = constantValue("hudWidth", in: constants), hudHeight = constantValue("hudHeight", in: constants)
    let fontSize = constantValue("hudFontSize", in: constants), lineHeight = constantValue("hudLineHeight", in: constants)
    let text = sample(strings,
        en: "Let's meet on Friday at three and go over the draft together.",
        ja: "金曜の3時に集まって、下書きを一緒に見直しましょう。")

    let canvasWidth: CGFloat = 880, canvasHeight: CGFloat = 360
    let svg = SVG()
    desktop(svg, width: canvasWidth, height: canvasHeight)

    // The app that receives the text: a plain document window with the cursor in it
    let doc = (x: CGFloat(32), y: CGFloat(32), w: CGFloat(440), h: CGFloat(296))
    svg.rect(doc.x, doc.y, doc.w, doc.h, radius: 10, fill: Color.white, filter: "window-shadow")
    svg.add(##"<path d="M\##(f(doc.x)) \##(f(doc.y + 28))h\##(f(doc.w))" stroke="#000" stroke-opacity="0.08"/>"##)
    for (index, color) in ["#d9d9dc", "#d9d9dc", "#d9d9dc"].enumerated() {
        svg.add(##"<circle cx="\##(f(doc.x + 16 + CGFloat(index) * 18))" cy="\##(f(doc.y + 14))" r="5.5" fill="\##(color)"/>"##)
    }
    svg.add(##"<path d="M\##(f(doc.x + 24)) \##(f(doc.y + 48))v20" stroke="#1d1d1f" stroke-width="1.5"/>"##)

    // The transcribed text, above the button
    let hudX = doc.x + doc.w + 40, hudY: CGFloat = 40
    svg.rect(hudX, hudY, hudWidth, hudHeight, radius: 12, fill: Color.card, stroke: "#000", strokeOpacity: 0.1, filter: "window-shadow")
    let headerY = hudY + 12 + 12
    waveform(svg, bars: 18, x: hudX + 16, centerY: headerY, color: Color.recording)
    let stopWidth = svg.text(strings.label("Stop", in: hud), x: hudX + hudWidth - 16, centerY: headerY, .callout, color: Color.secondary, anchorEnd: true)
    keyCap(svg, defaultShortcut("quickTranscriptionDefault"), right: hudX + hudWidth - 16 - stopWidth - 6, centerY: headerY)
    let textStyle = Style.sized(fontSize, .medium)
    for (index, line) in wrap(text, textStyle, limit: (hudWidth - 32) * 0.98).prefix(4).enumerated() {
        svg.text(line, x: hudX + 16, centerY: headerY + 12 + 8 + lineHeight * (CGFloat(index) + 0.5), textStyle, color: Color.label)
    }

    // The button: red while recording, with its pulse ring
    let cx = hudX + hudWidth / 2, cy = hudY + hudHeight + 16 + buttonSize / 2
    let inner = (buttonSize - 4) / 2
    svg.add(##"<circle cx="\##(f(cx))" cy="\##(f(cy))" r="\##(f(inner * 1.25))" fill="none" stroke="\##(Color.recording)" stroke-opacity="0.5" stroke-width="2"/>"##)
    svg.add(##"<circle cx="\##(f(cx))" cy="\##(f(cy))" r="\##(f(buttonSize / 2))" fill="#f4f4f6" fill-opacity="0.85" filter="url(#control-shadow)"/>"##)
    svg.add(##"<circle cx="\##(f(cx))" cy="\##(f(cy))" r="\##(f(inner))" fill="\##(Color.recording)"/>"##)
    svg.icon("stop.fill", x: cx - 9, centerY: cy, size: 18, color: Color.white)

    return svg.document(width: canvasWidth, height: canvasHeight, title: strings.label("Record with Floating Mic", in: "App/AppCommand.swift"))
}

/// The speech panel showing a translation, with the button to go back.
func translationControls(_ strings: Strings) -> String {
    // The panel shows the translation; the original was in the other language.
    let text = sample(strings,
        en: "どのアプリでも、文章を選んでショートカットを押すと、SpeechDock が読み上げます。",
        ja: "Select text in any app and press the shortcut, and SpeechDock reads it aloud.")
    let svg = SVG()
    speechWindow(svg, strings)
    panelSheet(svg, strings, text: text)
    panelButton(svg, x: margin + 12, title: strings.label("Show Original", in: translationView), icon: "arrow.uturn.backward")
    speechFooter(svg, strings)
    return panelDocument(svg, title: strings.label("Translation", in: "\(settingsDirectory)/SettingsCategory.swift"))
}

/// The window list with previews, opened from the paste button's menu.
func selectPasteTarget(_ strings: Strings) -> String {
    let view = transcriptionView
    let text = sample(strings,
        en: "Thanks for the update. I'll review the draft this afternoon and send my comments by tomorrow.",
        ja: "ご連絡ありがとうございます。今日の午後に下書きを確認し、明日までにコメントを送ります。")
    // Windows of macOS's own apps, with neutral titles
    let windows: [(app: String, title: String, tint: String)] = strings.language == "ja"
        ? [("テキストエディット", "週次報告", "#8e9aaf"), ("メモ", "アイデア", "#c9a227"), ("メール", "新規メッセージ", "#5b86b5")]
        : [("TextEdit", "Weekly Update", "#8e9aaf"), ("Notes", "Ideas", "#c9a227"), ("Mail", "New Message", "#5b86b5")]
    let svg = SVG()
    transcriptionWindow(svg, strings)
    panelSheet(svg, strings, text: text)
    let arrowX = transcriptionFooter(svg, strings, destination: (windows[0].app, windows[0].tint)) - 60

    // The popover, its arrow pointing at the paste button
    let popoverWidth: CGFloat = 520, popoverHeight: CGFloat = 320
    let top = panelFooterY + 15 + 14, left = margin + panelWidth - popoverWidth + 8
    svg.add(##"<path d="M\##(f(left + 12)) \##(f(top))H\##(f(arrowX - 11))L\##(f(arrowX)) \##(f(top - 11))L\##(f(arrowX + 11)) \##(f(top))H\##(f(left + popoverWidth - 12))a12 12 0 0 1 12 12V\##(f(top + popoverHeight - 12))a12 12 0 0 1-12 12H\##(f(left + 12))a12 12 0 0 1-12-12V\##(f(top + 12))a12 12 0 0 1 12-12z" fill="#f8f8f9" stroke="#000" stroke-opacity="0.12" filter="url(#window-shadow)"/>"##)

    // Left: the windows, one of them highlighted
    let listWidth: CGFloat = 240
    for (index, window) in windows.enumerated() {
        let cy = top + 10 + 24 + CGFloat(index) * 48
        let isSelected = index == 0
        if isSelected { svg.rect(left + 10, cy - 22, listWidth - 20, 44, radius: 7, fill: Color.accent) }
        appIcon(svg, x: left + 20, centerY: cy, size: 24, tint: window.tint)
        svg.text(window.app, x: left + 52, centerY: cy - 8, .body, color: isSelected ? Color.white : Color.label)
        svg.text(window.title, x: left + 52, centerY: cy + 9, .callout, color: isSelected ? Color.white : Color.secondary, opacity: isSelected ? 0.8 : 1)
    }
    svg.add(##"<path d="M\##(f(left + listWidth)) \##(f(top))v\##(f(popoverHeight))" stroke="#000" stroke-opacity="0.1"/>"##)

    // Right: what the window looks like, and the button to take it
    let use = strings.label("Use This Window", in: view)
    let previewX = left + listWidth + 14, previewWidth = popoverWidth - listWidth - 28
    let thumb = (x: previewX, y: top + 42, w: previewWidth, h: CGFloat(178))
    svg.rect(thumb.x, thumb.y, thumb.w, thumb.h, radius: 8, fill: Color.white, stroke: "#000", strokeOpacity: 0.12, filter: "control-shadow")
    svg.add(##"<path d="M\##(f(thumb.x)) \##(f(thumb.y + 18))h\##(f(thumb.w))" stroke="#000" stroke-opacity="0.08"/>"##)
    for (index, lineWidth) in ([0.45, 0.9, 0.82, 0.88, 0.6, 0.85, 0.7] as [CGFloat]).enumerated() {
        let y = thumb.y + 34 + CGFloat(index) * 17 + (index > 0 ? 6 : 0)
        svg.rect(thumb.x + 16, y, (thumb.w - 32) * lineWidth, index == 0 ? 8 : 5, radius: 2, fill: "#000", opacity: index == 0 ? 0.35 : 0.15)
    }
    let useWidth = width(use, .bodyMedium) + 28, useY = top + popoverHeight - 14 - 13
    let useX = previewX + (previewWidth - useWidth) / 2
    svg.rect(useX, useY - 13, useWidth, 26, radius: 7, fill: Color.accent)
    svg.text(use, x: useX + 14, centerY: useY, .bodyMedium, color: Color.white)

    return panelDocument(svg, title: strings.label("Paste Destination", in: view), extraHeight: top + popoverHeight - margin - panelHeight + 8)
}

/// Dragging out a screen region for OCR, over abstract screen content.
func ocrSelection(_ strings: Strings) -> String {
    let canvasWidth: CGFloat = 560, canvasHeight: CGFloat = 360
    let svg = SVG()
    // Screen content: a page of text drawn as bars
    svg.rect(0, 0, canvasWidth, canvasHeight, radius: 0, fill: "#f4f4f2")
    svg.rect(40, 30, 220, 14, radius: 3, fill: "#000", opacity: 0.55)
    let widths: [CGFloat] = [440, 410, 452, 380, 0, 430, 446, 398, 420, 300]
    for (index, w) in widths.enumerated() where w > 0 {
        svg.rect(40, 70 + CGFloat(index) * 22, w, 9, radius: 2, fill: "#000", opacity: 0.28)
    }

    // The overlay dims everything outside the selection
    let rect = (x: CGFloat(28), y: CGFloat(60), w: CGFloat(476), h: CGFloat(240))
    svg.add(##"<path d="M0 0H\##(f(canvasWidth))V\##(f(canvasHeight))H0Z M\##(f(rect.x)) \##(f(rect.y))v\##(f(rect.h))h\##(f(rect.w))v-\##(f(rect.h))Z" fill="#000" fill-opacity="0.3" fill-rule="evenodd"/>"##)
    svg.rect(rect.x, rect.y, rect.w, rect.h, radius: 0, fill: "#007aff", opacity: 0.2)
    svg.add(##"<rect x="\##(f(rect.x))" y="\##(f(rect.y))" width="\##(f(rect.w))" height="\##(f(rect.h))" fill="none" stroke="#fff" stroke-width="1.5" stroke-dasharray="5 3"/>"##)
    for (cx, cy) in [(rect.x, rect.y), (rect.x + rect.w, rect.y), (rect.x, rect.y + rect.h), (rect.x + rect.w, rect.y + rect.h)] {
        svg.add(##"<circle cx="\##(f(cx))" cy="\##(f(cy))" r="3" fill="#fff"/>"##)
    }

    // The size label under the selection, as the overlay draws it
    // The overlay pads the label with a space on each side.
    let label = "\(Int(rect.w)) × \(Int(rect.h))"
    let space = monospacedWidth(" ", size: 12, weight: .medium)
    let labelWidth = space + monospacedWidth(label, size: 12, weight: .medium) + space
    let labelHeight: CGFloat = 16
    let labelX = rect.x + rect.w / 2 - labelWidth / 2, labelY = rect.y + rect.h + 8
    svg.rect(labelX, labelY, labelWidth, labelHeight, radius: 0, fill: "#000", opacity: 0.7)
    monospacedText(svg, label, x: labelX + space, centerY: labelY + labelHeight / 2, size: 12, weight: 500, color: "#fff")

    return svg.document(width: canvasWidth, height: canvasHeight, title: strings.label("Speak Text on Screen", in: "Views/CommandPalette/ShortcutListView.swift"))
}

let paletteView = "Views/CommandPalette/CommandPaletteView.swift"

/// The strip of keys at the bottom of the command palette.
func paletteFooter(_ svg: SVG, x: CGFloat, y: CGFloat, width stripWidth: CGFloat, hints: [(keys: String, text: String)], trailing: (keys: String, text: String)? = nil) {
    let bottom = y + 44, right = x + stripWidth
    svg.add(##"<path d="M\##(f(x)) \##(f(y))H\##(f(right))V\##(f(bottom - 13))a13 13 0 0 1 -13 13H\##(f(x + 13))a13 13 0 0 1 -13 -13z" fill="#000" fill-opacity="0.06"/>"##)
    var hintX = x + 16
    for hint in hints {
        hintX += keyCap(svg, hint.keys, x: hintX, centerY: y + 22) + 6
        svg.text(hint.text, x: hintX, centerY: y + 22, .callout, color: Color.secondary)
        hintX += width(hint.text, .callout) + 16
    }
    if let trailing {
        svg.text(trailing.text, x: right - 16, centerY: y + 22, .callout, color: Color.secondary, anchorEnd: true)
        keyCap(svg, trailing.keys, right: right - 16 - width(trailing.text, .callout) - 6, centerY: y + 22)
    }
}

/// The command palette as it opens, with the default shortcuts.
func commandPalette(_ strings: Strings) -> String {
    let commands = "App/AppCommand.swift", logic = "Views/CommandPalette/CommandPalette.swift"
    struct Item { let key: String, icon: String, color: String, title: String, detail: String }
    func item(_ key: String, _ icon: String, _ color: String, _ title: String, _ detail: String = "") -> Item {
        guard source(logic).contains("key: \"\(key)\"") else { fail("\(logic) no longer uses the key \(key)") }
        guard source(commands).contains("\"\(icon)\"") else { fail("\(commands) no longer shows the symbol \(icon)") }
        return Item(key: key, icon: icon, color: color, title: strings.label(title, in: commands), detail: detail)
    }
    let sections: [[Item]] = [
        [item("R", "mic.fill", Color.recording, "Transcription", defaultShortcut("sttDefault")),
         item("M", "mic.badge.plus", Color.recording, "Record with Floating Mic", defaultShortcut("quickTranscriptionDefault")),
         item("F", "waveform", Color.recording, "Transcribe Audio File..."),
         item("H", "clock", Color.recording, "Transcription History", "›")],
        [item("T", "speaker.wave.2.fill", Color.accent, "Speak Selected Text", defaultShortcut("ttsDefault")),
         item("O", "text.viewfinder", Color.accent, "Speak Text on Screen...", defaultShortcut("ocrDefault"))],
        [item("S", "captions.bubble.fill", Color.violet, "Subtitles", defaultShortcut("subtitleDefault")),
         item(",", "gearshape.fill", Color.slate, "Settings...")],
    ]
    let rowHeight: CGFloat = 36, separator: CGFloat = 13, paletteWidth: CGFloat = 440
    let footerTop = 8 + CGFloat(sections.joined().count) * rowHeight + CGFloat(sections.count - 1) * separator + 8
    let svg = SVG()
    svg.rect(margin, margin, paletteWidth, footerTop + 44, radius: 13, fill: Color.window, stroke: "#000", strokeOpacity: 0.1, filter: "window-shadow")
    var y = margin + 8
    for (index, items) in sections.enumerated() {
        if index > 0 {
            svg.add(##"<path d="M\##(f(margin + 16)) \##(f(y + separator / 2))H\##(f(margin + paletteWidth - 16))" stroke="#000" stroke-opacity="0.1"/>"##)
            y += separator
        }
        for (row, item) in items.enumerated() {
            let isSelected = index == 0 && row == 0, centerY = y + rowHeight / 2, left = margin + 16
            if isSelected { svg.rect(margin + 8, y, paletteWidth - 16, rowHeight, radius: 8, fill: Color.accent) }
            svg.rect(left, centerY - 12, 24, 24, radius: 6, fill: "#fff", stroke: "#000", strokeOpacity: 0.16)
            svg.text(item.key, x: left + 12 - width(item.key, .sized(13, .semibold)) / 2, centerY: centerY, .sized(13, .semibold), color: Color.label)
            symbolTile(svg, item.icon, color: item.color, x: left + 35, centerY: centerY)
            svg.text(item.title, x: left + 67, centerY: centerY, .sized(14, .regular), color: isSelected ? "#fff" : Color.label)
            svg.text(item.detail, x: margin + paletteWidth - 16, centerY: centerY, .callout, color: isSelected ? "#fff" : Color.secondary, anchorEnd: true)
            y += rowHeight
        }
    }
    func hint(_ keys: String, _ text: String) -> (keys: String, text: String) { (strings.name(keys, in: paletteView), strings.label(text, in: paletteView)) }
    paletteFooter(svg, x: margin, y: margin + footerTop, width: paletteWidth,
                  hints: [hint("↑↓", "Select"), hint("return", "Run"), hint("esc", "Close")], trailing: hint("?", "All Shortcuts"))
    return svg.document(width: paletteWidth + margin * 2, height: footerTop + 44 + margin * 2, title: strings.label("Command Palette", in: "Views/CommandPalette/CommandPaletteManager.swift"))
}

/// The keyboard shortcut list, with the default shortcuts.
func shortcutsOverlay(_ strings: Strings) -> String {
    let view = "Views/CommandPalette/ShortcutListView.swift"
    typealias Section = (title: String, items: [PanelShortcut])
    let columns: [[Section]] = [
        [(strings.label("In Any App", in: view), globalShortcuts(strings, in: view)),
         (strings.label("Transcription Panel", in: view), panelShortcuts(strings, category: "STT Panel"))],
        [(strings.label("Speech Panel", in: view), panelShortcuts(strings, category: "TTS Panel")),
         (strings.label("Both Panels", in: view), panelShortcuts(strings, category: "Common"))],
    ]
    let rowHeight: CGFloat = 30, rowGap: CGFloat = 7, sectionGap: CGFloat = 16
    let sectionStyle = Style.sized(12, .semibold), titleStyle = Style.sized(19, .semibold)
    let columnWidths: [CGFloat] = columns.map { column in
        column.flatMap(\.items).map { 7 + max(140, width($0.name, .body)) + 14 + 4 + 14 + keyCapWidth($0.shortcut) + 7 }.max() ?? 0
    }
    func columnHeight(_ column: [Section]) -> CGFloat {
        column.map { sectionStyle.lineHeight + 3 + CGFloat($0.items.count) * (rowGap + rowHeight) }.reduce(0, +) + CGFloat(column.count - 1) * sectionGap
    }
    let columnsHeight = columns.map(columnHeight).max() ?? 0
    let listWidth = 24 + columnWidths.reduce(0, +) + 32 + 24
    let footerTop = 24 + titleStyle.lineHeight + 20 + columnsHeight + 24 + 8
    let listHeight = footerTop + 44

    let svg = SVG()
    let left = margin, top = margin
    let title = strings.label("Keyboard Shortcuts", in: view)
    svg.rect(left, top, listWidth, listHeight, radius: 13, fill: Color.window, stroke: "#000", strokeOpacity: 0.1, filter: "window-shadow")
    svg.text(title, x: left + 24, centerY: top + 24 + titleStyle.lineHeight / 2, titleStyle, color: Color.label)

    var columnX = left + 24
    for (index, column) in columns.enumerated() {
        var y = top + 24 + titleStyle.lineHeight + 20
        for section in column {
            svg.text(section.title, x: columnX, centerY: y + sectionStyle.lineHeight / 2, sectionStyle, color: Color.secondary)
            y += sectionStyle.lineHeight + 3
            for item in section.items {
                y += rowGap
                svg.text(item.name, x: columnX + 7, centerY: y + rowHeight / 2, .body, color: Color.label)
                keyCap(svg, item.shortcut, right: columnX + columnWidths[index] - 7, centerY: y + rowHeight / 2)
                y += rowHeight
            }
            y += sectionGap
        }
        columnX += columnWidths[index] + 32
    }

    paletteFooter(svg, x: left, y: top + footerTop, width: listWidth, hints: [("esc", strings.label("Back", in: paletteView))])
    return svg.document(width: listWidth + margin * 2, height: listHeight + margin * 2, title: title)
}

/// The empty transcription panel while an audio file is dragged over it.
func fileTranscription(_ strings: Strings) -> String {
    let view = transcriptionView
    let svg = SVG()
    transcriptionWindow(svg, strings)
    panelSheet(svg, strings, text: "")

    // What the empty panel says
    let centerX = margin + panelWidth / 2, centerY = panelTextTop + panelTextHeight / 2
    let titleStyle = Style.sized(19, .semibold)
    let title = strings.label("Turn speech into text", in: view)
    svg.text(title, x: centerX - width(title, titleStyle) / 2, centerY: centerY - 38, titleStyle, color: Color.label)
    let record = strings.label("Record", in: "Models/KeyboardShortcutSettings.swift")
    guard let keys = panelShortcuts(strings, category: "STT Panel").first(where: { $0.name == record })?.shortcut else { fail("no shortcut to record") }
    let action = strings.label("starts recording", in: view)
    let rowLeft = centerX - (keyCapWidth(keys) + 7 + width(action, .body)) / 2
    svg.text(action, x: rowLeft + keyCap(svg, keys, x: rowLeft, centerY: centerY - 2) + 7, centerY: centerY - 2, .body, color: Color.secondary)
    let note = strings.label("You can also drop an audio file here.", in: view)
    svg.text(note, x: centerX - width(note, .body) / 2, centerY: centerY + 30, .body, color: Color.secondary)

    // The border while a file is over the sheet
    svg.add(##"<rect x="\##(f(margin + 11.5))" y="\##(f(panelTextTop + 1.5))" width="\##(f(panelWidth - 23))" height="\##(f(panelTextHeight - 3))" rx="9" fill="none" stroke="\##(Color.accent)" stroke-width="3"/>"##)

    // The file being dragged, with the pointer
    let fileX = centerX + 210, fileY = centerY - 34
    svg.add(##"<path d="M\##(f(fileX)) \##(f(fileY))h34l14 14v50h-48z" fill="#fbfbfb" stroke="#b8b8bd" stroke-width="1"/><path d="M\##(f(fileX + 34)) \##(f(fileY))v14h14" fill="#e6e6ea" stroke="#b8b8bd" stroke-width="1"/>"##)
    svg.icon("waveform", x: fileX + 12, centerY: fileY + 38, size: 24, color: Color.secondary)
    let fileName = "interview.m4a"
    svg.text(fileName, x: fileX + 24 - width(fileName, .callout) / 2, centerY: fileY + 64 + 4 + Style.callout.lineHeight / 2, .callout, color: Color.label)
    svg.icon("pointer", x: fileX + 38, centerY: fileY + 46, size: 18, color: "#000")

    transcriptionFooter(svg, strings, destination: nil, hasText: false)
    return panelDocument(svg, title: note)
}
