// The Settings window's figures, drawn with the parts of generate-doc-figures.swift.
//
// Each page is described as data (sections of rows, as the page's Form lays
// them out) and drawn by one renderer for the window, its sidebar and the
// grouped form. The window is as tall as its page, up to a limit where a longer
// page is cut.

import AppKit

let settingsFigures: [Figure] = [
    ("settings-general", settingsGeneral),
    ("settings-stt", settingsSTT),
    ("settings-tts", settingsTTS),
    ("settings-translation", settingsTranslation),
    ("settings-subtitle", settingsSubtitle),
    ("settings-shortcuts", settingsShortcuts),
    ("settings-text-replacement", settingsTextReplacement),
    ("settings-apikeys", settingsAPIKeys),
]

/// Symbols these figures use besides the shared ones, on the same 16 × 16 grid.
let settingsIcons: [String: String] = [
    "chevron.up.down": #"<path d="M5 6.2L8 3.4l3 2.8M5 9.8L8 12.6l3-2.8" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "arrow.counterclockwise": #"<path d="M3.4 6.2A5 5 0 1 1 3 9.5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" fill="none"/><path d="M2.6 2.8v3.6h3.6" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "arrow.right": #"<path d="M2 8h11M9 4l4 4-4 4" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
]

// MARK: - Reading the app

let settingsDirectory = "Views/Settings"

/// The sidebar's categories in order: name key, symbol and colour.
func settingsCategories() -> [(id: String, name: String, icon: String, color: String)] {
    let path = "\(settingsDirectory)/SettingsCategory.swift"
    let text = source(path)
    func pairs(_ pattern: String) -> [String: String] {
        let regex = try! NSRegularExpression(pattern: pattern)
        var result: [String: String] = [:]
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            let value = String(text[Range(match.range(at: 2), in: text)!])
            for id in text[Range(match.range(at: 1), in: text)!].split(separator: ",") {
                result[id.trimmingCharacters(in: CharacterSet(charactersIn: " ."))] = value
            }
        }
        return result
    }
    let names = pairs(#"case \.(\w+): return NSLocalizedString\("([^"]+)""#)
    let icons = pairs(#"case \.(\w+): return "([^"]+)""#)
    let colors = pairs(#"case (\.[\w., ]+): return Palette\.(\w+)"#)
    let order = try! NSRegularExpression(pattern: #"^    case (\w+)$"#, options: .anchorsMatchLines)
    return order.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
        let id = String(text[Range(match.range(at: 1), in: text)!])
        guard let name = names[id], let icon = icons[id], let color = colors[id] else { fail("\(path) has no name, icon or colour for \(id)") }
        return (id, name, icon, palette(color))
    }
}

/// A `static let name = value` of a source file.
func staticValue(_ name: String, in path: String) -> String {
    let text = source(path)
    let regex = try! NSRegularExpression(pattern: #"static let \#(name)(?:: \w+)? = ([^\s{]+)"#)
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { fail("\(path) has no \(name)") }
    return String(text[Range(match.range(at: 1), in: text)!])
}

func number(_ name: String, in path: String = "App/AppState.swift") -> Double {
    guard let value = Double(defaultValue(name, in: path)) else { fail("\(name) in \(path) is not a number") }
    return value
}

func flag(_ name: String, in path: String = "App/AppState.swift") -> Bool {
    defaultValue(name, in: path) == "true"
}

/// The raw value of an enum case, as in `case openAI = "OpenAI"`.
func rawValue(_ name: String, in path: String) -> String {
    let text = source(path)
    guard let range = text.range(of: #"case \#(name) = "[^"]+""#, options: .regularExpression) else { fail("\(path) has no case \(name)") }
    return String(text[range].split(separator: "\"")[1])
}

/// The localization key a case's display name uses, as in
/// `case .floating: return NSLocalizedString("Floating", ...`.
func displayNameKey(_ name: String, in path: String) -> String {
    let text = source(path)
    guard let range = text.range(of: #"case \.\#(name): return NSLocalizedString\("[^"]+""#, options: .regularExpression) else { fail("\(path) has no display name for \(name)") }
    return String(text[range].split(separator: "\"")[1])
}

// MARK: - The page as data

enum SettingsRow {
    case picker(String, String)
    case toggle(String, on: Bool, enabled: Bool = true)
    /// A slider: label, value text and position 0...1.
    case slider(String, String, position: CGFloat)
    /// Buttons at the left and at the right.
    case buttons(left: [String] = [], right: [String] = [], disabled: Set<String> = [])
    case shortcut(String, String, canReset: Bool)
    case permission(icon: String, color: String, String, use: String, status: String)
    case key(provider: String, status: String, button: String)
    case replacement(String, with: String)
}

struct SettingsSection {
    var header: String?
    var rows: [SettingsRow]
    var footer: String?
}

// MARK: - Drawing

let settingsWindowWidth: CGFloat = 760
let settingsMaxHeight: CGFloat = 640
let sidebarWidth: CGFloat = 200
let formLeft = margin + sidebarWidth + 20
let formWidth = settingsWindowWidth - sidebarWidth - 40
let rowPad: CGFloat = 12

/// A Settings window showing the category's page.
func settingsPage(_ strings: Strings, category id: String, _ sections: [SettingsSection]) -> String {
    let svg = SVG()
    let categories = settingsCategories()
    guard let selected = categories.first(where: { $0.id == id }) else { fail("no settings category \(id)") }
    let title = strings.label(selected.name, in: "\(settingsDirectory)/SettingsCategory.swift")
    let left = margin, top = margin, pageTop = margin + titleBarHeight
    let sidebarHeight = titleBarHeight + 10 + CGFloat(categories.count) * 34 + 16
    let pageBottom = settingsForm(nil, sections, top: pageTop + 16)
    let height = min(settingsMaxHeight, max(sidebarHeight, pageBottom - margin + 8))

    svg.definitions.append("<clipPath id=\"settings-window\"><rect x=\"\(f(left))\" y=\"\(f(top))\" width=\"\(f(settingsWindowWidth))\" height=\"\(f(height))\" rx=\"12\"/></clipPath>")
    svg.rect(left, top, settingsWindowWidth, height, radius: 12, fill: "#ffffff", stroke: "#000", strokeOpacity: 0.12, filter: "window-shadow")
    svg.add("<g clip-path=\"url(#settings-window)\">")
    svg.rect(left, pageTop, sidebarWidth, height - titleBarHeight, radius: 0, fill: "#f5f5f7")
    svg.add("<path d=\"M\(f(left)) \(f(pageTop))h\(f(settingsWindowWidth))M\(f(left + sidebarWidth)) \(f(pageTop))V\(f(top + height))\" stroke=\"#000\" stroke-opacity=\"0.08\"/>")
    titleBar(svg, title)
    var y = pageTop + 10
    for category in categories {
        let isSelected = category.id == id
        if isSelected { svg.rect(left + 10, y, sidebarWidth - 20, 34, radius: 8, fill: Color.accent) }
        symbolTile(svg, category.icon, color: category.color, x: left + 19, centerY: y + 17)
        svg.text(strings.label(category.name, in: "\(settingsDirectory)/SettingsCategory.swift"), x: left + 48, centerY: y + 17, .body,
                 color: isSelected ? Color.white : Color.label)
        y += 34
    }
    settingsForm(svg, sections, top: pageTop + 16)
    svg.add("</g>")
    return svg.document(width: settingsWindowWidth + margin * 2, height: height + margin * 2, title: title)
}

/// Draws the sections of a grouped form, or only measures them; returns the bottom.
@discardableResult
func settingsForm(_ svg: SVG?, _ sections: [SettingsSection], top: CGFloat) -> CGFloat {
    var y = top
    for section in sections {
        if let header = section.header {
            svg?.text(header, x: formLeft + rowPad, centerY: y + Style.headline.lineHeight / 2, .headline, color: Color.label)
            y += Style.headline.lineHeight + 8
        }
        let heights = section.rows.map(rowHeight)
        svg?.rect(formLeft, y, formWidth, heights.reduce(0, +), radius: 10, fill: "#f7f7f8")
        for (index, row) in section.rows.enumerated() {
            if index > 0 {
                svg?.add("<path d=\"M\(f(formLeft + rowPad)) \(f(y))h\(f(formWidth - rowPad * 2))\" stroke=\"#000\" stroke-opacity=\"0.08\"/>")
            }
            if let svg { draw(svg, row, centerY: y + heights[index] / 2) }
            y += heights[index]
        }
        if let footer = section.footer {
            y += 8
            for line in wrap(footer, .callout, limit: (formWidth - rowPad * 2) * 0.98) {
                svg?.text(line, x: formLeft + rowPad, centerY: y + Style.callout.lineHeight / 2, .callout, color: Color.secondary)
                y += Style.callout.lineHeight
            }
        }
        y += 22
    }
    return y - 22 + 16
}

func rowHeight(_ row: SettingsRow) -> CGFloat {
    switch row {
    case .key: return 56
    case let .permission(_, _, _, use, status): return 40 + 16 * CGFloat(useLines(use, status: status).count)
    default: return 38
    }
}

/// What a permission is for, in lines that leave room for its status.
func useLines(_ use: String, status: String) -> [String] {
    wrap(use, .callout, limit: formWidth - rowPad * 2 - 32 - width(status, .body) - 19 - 16)
}

func draw(_ svg: SVG, _ row: SettingsRow, centerY y: CGFloat) {
    let x = formLeft + rowPad, right = formLeft + formWidth - rowPad
    /// A name, and what it is for in the lines under it.
    func lines(_ name: String, _ details: [String], x: CGFloat) {
        var lineY = y - 8 * CGFloat(details.count) - 1
        svg.text(name, x: x, centerY: lineY, .body, color: Color.label)
        for detail in details {
            lineY += lineY < y - 8 * CGFloat(details.count) ? 18 : 16
            svg.text(detail, x: x, centerY: lineY, .callout, color: Color.secondary)
        }
    }
    switch row {
    case let .picker(label, value):
        svg.text(label, x: x, centerY: y, .body, color: Color.label)
        svg.add("<circle cx=\"\(f(right - 10))\" cy=\"\(f(y))\" r=\"10\" fill=\"#000\" fill-opacity=\"0.07\"/>")
        svg.icon("chevron.up.down", x: right - 16, centerY: y, size: 12, color: Color.label)
        svg.text(value, x: right - 28, centerY: y, .body, color: Color.secondary, anchorEnd: true)
    case let .toggle(label, on, enabled):
        faded(svg, enabled ? 1 : 0.4) {
            svg.text(label, x: x, centerY: y, .body, color: Color.label)
            switchControl(svg, right: right, centerY: y, on: on)
        }
    case let .slider(label, value, position):
        svg.text(label, x: x, centerY: y, .body, color: Color.label)
        svg.text(value, x: right, centerY: y, .body, color: Color.secondary, anchorEnd: true)
        let left = right - 52 - 10 - 200, knob = left + 12 + 176 * position
        svg.rect(left, y - 2.5, 200, 5, radius: 2.5, fill: "#000", opacity: 0.1)
        svg.rect(left, y - 2.5, knob - left, 5, radius: 2.5, fill: Color.accent)
        svg.rect(knob - 11, y - 8, 22, 16, radius: 8, fill: Color.white, filter: "control-shadow")
    case let .buttons(leftTitles, rightTitles, disabled):
        var edge = x
        for title in leftTitles { edge = pushButton(svg, x: edge, centerY: y, title: title).right + 8 }
        edge = right
        for title in rightTitles.reversed() { edge = pushButton(svg, right: edge, centerY: y, title: title, enabled: !disabled.contains(title)).left - 8 }
    case let .shortcut(label, keys, canReset):
        svg.text(label, x: x, centerY: y, .body, color: Color.label)
        if canReset { svg.icon("arrow.counterclockwise", x: right - 14, centerY: y, size: 14, color: Color.secondary) }
        pushButton(svg, right: canReset ? right - 22 : right, centerY: y, title: keys, minWidth: 140)
    case let .permission(icon, color, name, use, status):
        symbolTile(svg, icon, color: color, x: x, centerY: y)
        lines(name, useLines(use, status: status), x: x + 21 + 11)
        let w = svg.text(status, x: right, centerY: y, .body, color: Color.secondary, anchorEnd: true)
        svg.icon("checkmark", x: right - w - 5 - 14, centerY: y, size: 14, color: Color.ready)
    case let .key(provider, status, button):
        svg.add("<circle cx=\"\(f(x + 4))\" cy=\"\(f(y))\" r=\"4\" fill=\"#000\" fill-opacity=\"0.2\"/>")
        lines(provider, [status], x: x + 8 + 11)
        pushButton(svg, right: right, centerY: y, title: button)
    case let .replacement(name, replacement):
        switchControl(svg, right: x + 34, centerY: y, on: false)
        svg.text(name, x: x + 42, centerY: y, .body, color: Color.label)
        svg.icon("arrow.right", x: x + 170, centerY: y, size: 13, color: Color.secondary)
        svg.rect(x + 191, y - 12, right - 22 - x - 191, 24, radius: 6, fill: Color.white, stroke: "#000", strokeOpacity: 0.12)
        svg.text(replacement, x: x + 199, centerY: y, .body, color: Color.label)
        svg.icon("arrow.counterclockwise", x: right - 14, centerY: y, size: 14, color: Color.secondary)
    }
}

/// A switch, its right edge at `right`.
func switchControl(_ svg: SVG, right: CGFloat, centerY: CGFloat, on: Bool) {
    svg.rect(right - 34, centerY - 8, 34, 16, radius: 8, fill: on ? Color.accent : "#000", opacity: on ? 1 : 0.13)
    svg.rect(on ? right - 21.5 : right - 32.5, centerY - 6.5, 20, 13, radius: 6.5, fill: Color.white, filter: "control-shadow")
}

/// A push button; returns its edges.
@discardableResult
func pushButton(_ svg: SVG, x: CGFloat? = nil, right: CGFloat? = nil, centerY: CGFloat, title: String, enabled: Bool = true, minWidth: CGFloat = 0) -> (left: CGFloat, right: CGFloat) {
    let w = max(minWidth, width(title, .body) + 24)
    let left = x ?? (right! - w)
    svg.rect(left, centerY - 12, w, 24, radius: 6, fill: "#000", opacity: enabled ? 0.08 : 0.04)
    svg.text(title, x: left + (w - width(title, .body)) / 2, centerY: centerY, .body, color: Color.label, opacity: enabled ? 1 : 0.35)
    return (left, left + w)
}

// MARK: - Pages

func settingsGeneral(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/GeneralSettingsView.swift", permissions = "\(settingsDirectory)/PermissionSetupView.swift"
    let state = "App/AppState.swift"
    let size = number("panelTextFontSize")
    let low = Double(staticValue("minPanelTextFontSize", in: state))!, high = Double(staticValue("maxPanelTextFontSize", in: state))!
    let style = displayNameKey(String(defaultValue("panelStyle", in: state).dropFirst()), in: state)
    let granted = strings.label("Granted", in: "Models/PermissionAccess.swift")
    return settingsPage(strings, category: "general", [
        SettingsSection(rows: [.toggle(strings.label("Open at Login", in: view), on: false)]),
        SettingsSection(header: strings.label("Transcription and Speech Panels", in: view), rows: [
            .picker(strings.label("Window Style", in: view), strings.label(style, in: state)),
            .slider(strings.label("Text Size", in: view), "\(Int(size)) pt", position: CGFloat((size - low) / (high - low))),
        ], footer: strings.label("A floating panel stays in front of other apps. A new style applies the next time a panel opens.", in: view)),
        SettingsSection(header: strings.label("Permissions", in: view), rows: [
            .permission(icon: "mic.fill", color: Color.recording, strings.label("Microphone", in: permissions),
                        use: strings.label("Transcribing what you say", in: permissions), status: granted),
            .permission(icon: "macwindow.on.rectangle", color: Color.accent, strings.label("System & App Protection Override", in: "Services/AppControlAccess.swift"),
                        use: strings.label("Pasting into other apps and speaking text selected in them", in: permissions), status: granted),
            .permission(icon: "rectangle.dashed.badge.record", color: Color.violet, strings.label("Screen Recording", in: permissions),
                        use: strings.label("Speaking text on the screen, recording the sound of this Mac and previewing windows", in: permissions), status: granted),
        ], footer: strings.label("If Screen Recording still does not work after you allow it, quit and reopen SpeechDock.", in: permissions)),
    ])
}

/// The note under a provider's settings while no API key is set.
func missingKeysNote(_ strings: Strings) -> String {
    strings.label("Providers without an API key are not listed. Add keys under API Keys.", in: "\(settingsDirectory)/SettingsParts.swift")
}

func settingsSTT(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/STTSettingsView.swift"
    let limit = staticValue("defaultLimit", in: "Services/TranscriptionHistoryService.swift")
    return settingsPage(strings, category: "speechToText", [
        SettingsSection(rows: [
            .picker(strings.label("Provider", in: view), caseValue("macOS", in: "Services/RealtimeSTT/RealtimeSTTProtocol.swift")),
            .picker(strings.label("Model", in: view), strings.name("Apple Speech", in: "Services/RealtimeSTT/SpeechAnalyzerSTT.swift")),
            .picker(strings.label("Language", in: view), languages(strings).spoken),
            .picker(strings.label("Audio Input", in: view), strings.label("Microphone", in: transcriptionView)),
        ], footer: missingKeysNote(strings)),
        SettingsSection(header: strings.label("Panel", in: view), rows: [
            .toggle(strings.label("Start recording when the panel opens", in: view), on: flag("sttAutoStart")),
            .toggle(strings.label("Close the panel after pasting", in: view), on: flag("closePanelAfterPaste")),
        ]),
        SettingsSection(header: strings.label("History", in: view), rows: [
            .picker(strings.label("Transcriptions to Keep", in: view), strings.label("Last %d", in: view).replacingOccurrences(of: "%d", with: limit)),
        ], footer: strings.label("Saved on this Mac. Open them from Transcription History in the menu bar menu.", in: view)),
    ])
}

func settingsTTS(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/TTSSettingsView.swift"
    let speed = number("selectedTTSSpeed")
    return settingsPage(strings, category: "textToSpeech", [
        SettingsSection(rows: [
            .picker(strings.label("Provider", in: view), caseValue("macOS", in: "Services/TTS/TTSProtocol.swift")),
            .picker(strings.label("Model", in: view), strings.label("System Default", in: "Services/TTS/MacOSTTS.swift")),
            .picker(strings.label("Voice", in: view), strings.label("Auto (detect language)", in: "Services/TTS/MacOSTTS.swift")),
            .picker(strings.label("Audio Output", in: view), strings.label("System Default", in: "Services/AudioOutputManager.swift")),
        ], footer: missingKeysNote(strings)),
        SettingsSection(rows: [.slider(strings.label("Speed", in: view), String(format: "%.1f×", speed), position: CGFloat((speed - 0.5) / 1.5))]),
        SettingsSection(header: strings.label("Panel", in: view), rows: [
            .toggle(strings.label("Start speaking when the panel opens with text", in: view), on: flag("ttsAutoSpeak")),
        ]),
    ])
}

func settingsTranslation(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/TranslationSettingsView.swift"
    let translates = flag("subtitleTranslationEnabled")
    return settingsPage(strings, category: "translation", [
        SettingsSection(rows: [
            .picker(strings.label("Provider", in: view), caseValue("macOS", in: "Models/TranslationProvider.swift")),
            .picker(strings.label("Translate to", in: view), languages(strings).target),
        ], footer: strings.label("Languages appear here once downloaded in System Settings > General > Language & Region > Translation Languages.", in: view)),
        SettingsSection(header: strings.label("Subtitles", in: view), rows: [
            .toggle(strings.label("Translate subtitles", in: view), on: translates),
            .toggle(strings.label("Show the original above the translation", in: view), on: flag("subtitleShowOriginal"), enabled: translates),
        ]),
    ])
}

func settingsSubtitle(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/SubtitleSettingsView.swift", positions = "Models/SubtitlePosition.swift"
    let isOn = flag("subtitleModeEnabled")
    let size = number("subtitleFontSize"), opacity = number("subtitleOpacity"), background = number("subtitleBackgroundOpacity")
    let position = displayNameKey(String(defaultValue("subtitlePosition", in: "App/AppState.swift").dropFirst()), in: positions)
    return settingsPage(strings, category: "subtitle", [
        SettingsSection(rows: [
            .toggle(strings.label("Show subtitles while recording", in: view), on: isOn),
            .toggle(strings.label("Hide the transcription panel meanwhile", in: view), on: flag("subtitleHidePanelWhenActive"), enabled: isOn),
        ]),
        SettingsSection(header: strings.label("Appearance", in: view), rows: [
            .picker(strings.label("Position", in: view), strings.label(position, in: positions)),
            .picker(strings.label("Lines", in: view), defaultValue("subtitleMaxLines", in: "App/AppState.swift")),
            .slider(strings.label("Text Size", in: view), "\(Int(size)) pt", position: CGFloat((size - 18) / 30)),
            .slider(strings.label("Text Opacity", in: view), "\(Int(opacity * 100))%", position: CGFloat((opacity - 0.3) / 0.7)),
            .slider(strings.label("Background Opacity", in: view), "\(Int(background * 100))%", position: CGFloat((background - 0.1) / 0.8)),
            .buttons(right: [strings.label("Restore Defaults", in: view)]),
        ]),
    ])
}

/// The shortcuts that work in any app, as Settings and the shortcut list name them.
func globalShortcuts(_ strings: Strings, in view: String) -> [PanelShortcut] {
    [("Transcription", "sttDefault"), ("Speak Selected Text", "ttsDefault"), ("Speak Text on Screen", "ocrDefault"),
     ("Subtitles", "subtitleDefault"), ("Record with Floating Mic", "quickTranscriptionDefault"), ("Show Shortcuts", "shortcutHUDDefault")]
        .map { PanelShortcut(name: strings.label($0.0, in: view), shortcut: defaultShortcut($0.1)) }
}

func settingsShortcuts(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/ShortcutSettingsView.swift"
    return settingsPage(strings, category: "shortcuts", [
        SettingsSection(header: strings.label("In Any App", in: view),
                        rows: globalShortcuts(strings, in: view).map { .shortcut($0.name, $0.shortcut, canReset: false) },
                        footer: strings.label("Click a shortcut, then press the new keys. Include at least one of ⌘, ⌥, ⌃ and ⇧.", in: view)),
        SettingsSection(header: strings.label("In the Transcription Panel", in: view),
                        rows: panelShortcuts(strings, category: "STT Panel").map { .shortcut($0.name, $0.shortcut, canReset: true) }),
    ])
}

func settingsTextReplacement(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/TextReplacementSettingsView.swift", service = "Services/TextReplacementService.swift"
    let export = strings.label("Export...", in: view)
    return settingsPage(strings, category: "textReplacement", [
        SettingsSection(rows: ["url", "email", "filePath"].map {
            .replacement(strings.label(displayNameKey($0, in: service), in: service), with: caseValue($0, in: service).trimmingCharacters(in: .whitespaces))
        }, footer: strings.label("Replaced when text is read aloud, copied or pasted.", in: view)),
        SettingsSection(header: strings.label("Your Replacements", in: view), rows: [
            .buttons(left: [strings.label("Add", in: view)], right: [strings.label("Import...", in: view), export], disabled: [export]),
        ]),
    ])
}

func settingsAPIKeys(_ strings: Strings) -> String {
    let view = "\(settingsDirectory)/APISettingsView.swift", providers = "Models/STTProvider.swift"
    return settingsPage(strings, category: "apiKeys", [
        SettingsSection(rows: ["openAI", "gemini", "elevenLabs", "grok"].map {
            .key(provider: rawValue($0, in: providers), status: strings.label("Not Set", in: view), button: strings.label("Add Key...", in: view))
        }, footer: strings.label("Transcription, speech and translation work without a key by using macOS. A key adds the provider's voices, models and languages, and the provider charges for their use.", in: view)),
    ])
}
