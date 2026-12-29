// Draws the schematic figures of the documentation: docs/images/<name>.svg for
// the English pages and docs/images/ja/<name>.svg for the Japanese ones.
// This file has the shared parts and the panels; doc-figures-settings.swift
// draws the Settings window and doc-figures-tools.swift the smaller tools.
//
// A figure's layout is written here. What it shows is read from the app:
// - a label's text from Resources/<language>.lproj/Localizable.strings, and the
//   label must still appear in the view that shows it, so a control that is
//   renamed or removed stops this script;
// - language and provider names from the models that define them;
// - text widths from the system font the panels use;
// - counts from the app's own code (Utilities/TextStatistics.swift), compiled
//   with this file.
//
// Run from the repository root:
//
//     rake docs:figures
//
// Edit this file, not the generated SVGs.

import AppKit

// MARK: - Reading the app

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("generate-doc-figures: \(message)\n".utf8))
    exit(1)
}

func source(_ path: String) -> String {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fail("cannot read \(path)") }
    return text
}

func unescape(_ s: String) -> String {
    s.replacingOccurrences(of: "\\\"", with: "\"").replacingOccurrences(of: "\\n", with: "\n")
}

/// The key/value pairs of a Localizable.strings file.
func localizedStrings(_ language: String) -> [String: String] {
    let pattern = try! NSRegularExpression(pattern: #"^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";"#, options: .anchorsMatchLines)
    let text = source("Resources/\(language).lproj/Localizable.strings")
    var table: [String: String] = [:]
    for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
        let key = String(text[Range(match.range(at: 1), in: text)!])
        let value = String(text[Range(match.range(at: 2), in: text)!])
        table[unescape(key)] = unescape(value)
    }
    return table
}

/// The value a Swift source assigns to a case, as in `case .english: return "English"`
/// or `case macOS = "macOS"`.
func caseValue(_ name: String, in path: String) -> String {
    let text = source(path)
    for pattern in [#"case \.\#(name): return "([^"]+)""#, #"case \#(name) = "([^"]+)""#] {
        let regex = try! NSRegularExpression(pattern: pattern)
        if let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) {
            return String(text[Range(match.range(at: 1), in: text)!])
        }
    }
    fail("\(path) has no case \(name)")
}

struct Strings {
    let language: String
    let table: [String: String]

    /// The text of a label that `view` shows, in this figure's language.
    func label(_ key: String, in view: String) -> String {
        guard source(view).contains("\"\(key)\"") else { fail("\(view) no longer shows \"\(key)\"") }
        guard let value = table[key] else { fail("\(language).lproj has no \"\(key)\"") }
        return value
    }

    /// A name `view` shows as it is, untranslated.
    func name(_ text: String, in view: String) -> String {
        guard source(view).contains("\"\(text)\"") else { fail("\(view) no longer shows \"\(text)\"") }
        return text
    }
}

// MARK: - Measuring text

enum Style {
    case body, bodyMedium, callout, calloutMedium, headline, text(CGFloat), sized(CGFloat, NSFont.Weight)

    var font: NSFont {
        switch self {
        case .body: return .systemFont(ofSize: 13)
        case .bodyMedium: return .systemFont(ofSize: 13, weight: .medium)
        case .callout: return .systemFont(ofSize: 12)
        case .calloutMedium: return .systemFont(ofSize: 12, weight: .medium)
        case .headline: return .systemFont(ofSize: 13, weight: .bold)
        case .text(let size): return .systemFont(ofSize: size)
        case .sized(let size, let weight): return .systemFont(ofSize: size, weight: weight)
        }
    }

    var weight: Int {
        switch self {
        case .bodyMedium, .calloutMedium: return 500
        case .headline: return 700
        case .sized(_, let weight):
            switch weight {
            case .medium: return 500
            case .semibold: return 600
            case .bold: return 700
            default: return 400
            }
        default: return 400
        }
    }

    var lineHeight: CGFloat {
        let font = self.font
        return ceil(font.ascender - font.descender + font.leading)
    }
}

/// The font a browser draws the figure's text with: the system font, and for
/// Japanese the Hiragino Sans weight a browser picks (AppKit's own fallback
/// is a narrower interface face that browsers do not use).
func measuringFont(_ style: Style) -> NSFont {
    let font = style.font
    let hiragino = style.weight >= 600 ? "HiraginoSans-W6" : style.weight >= 500 ? "HiraginoSans-W4" : "HiraginoSans-W3"
    let descriptor = font.fontDescriptor.addingAttributes([.cascadeList: [NSFontDescriptor(name: hiragino, size: font.pointSize)]])
    return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
}

func width(_ text: String, _ style: Style) -> CGFloat {
    ceil(NSAttributedString(string: text, attributes: [.font: measuringFont(style)]).size().width)
}

/// Splits text into lines no wider than `limit`: between words of Latin text,
/// and between any two characters of text written without spaces.
func wrap(_ text: String, _ style: Style, limit: CGFloat) -> [String] {
    var units: [String] = []
    for character in text {
        if character.isASCII, character != " ", let last = units.last, let previous = last.last, previous.isASCII, previous != " " {
            units[units.count - 1].append(character)
        } else {
            units.append(String(character))
        }
    }
    var lines: [String] = []
    var line = ""
    for unit in units {
        if !line.isEmpty && width(line + unit, style) > limit {
            lines.append(line)
            line = unit.hasPrefix(" ") ? String(unit.dropFirst()) : unit
        } else {
            line += unit
        }
    }
    if !line.isEmpty { lines.append(line) }
    return lines
}

// MARK: - Drawing

/// The light-mode colours of Views/Components/Palette.swift, and the neutrals
/// macOS draws its own controls with.
enum Color {
    static let window = palette("window")
    static let card = palette("card")
    static let accent = palette("accent")
    static let recording = palette("recording")
    static let ready = palette("ready")
    static let slate = palette("slate")
    static let violet = palette("violet")
    static let label = "#1d1d1f"
    static let secondary = "#7a7a7e"
    static let white = "#ffffff"
}

func palette(_ name: String) -> String {
    let path = "Views/Components/Palette.swift"
    let text = source(path)
    let regex = try! NSRegularExpression(pattern: #"static let \#(name)(?:NS)? = (?:color|nsColor)\(light: 0x(\w\w)_(\w\w)_(\w\w)"#)
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { fail("\(path) has no \(name)") }
    return "#" + (1...3).map { text[Range(match.range(at: $0), in: text)!].lowercased() }.joined()
}

func f(_ v: CGFloat) -> String {
    let rounded = (v * 10).rounded() / 10
    return rounded == rounded.rounded() ? String(Int(rounded)) : String(Double(rounded))
}

func xml(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
}

/// The symbols, drawn on a 16 × 16 grid. They stand for the system symbols the
/// panels use; they are drawn here rather than copied.
let baseIcons: [String: String] = [
    "waveform": #"<path d="M2 6v4M5 3.5v9M8 1.5v13M11 3.5v9M14 6v4" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"/>"#,
    "mic.fill": #"<rect x="5.5" y="1" width="5" height="8.5" rx="2.5" fill="currentColor"/><path d="M3.5 7.5a4.5 4.5 0 0 0 9 0M8 12v3" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" fill="none"/>"#,
    "chevron.down": #"<path d="M4 6l4 4 4-4" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "doc.on.clipboard": #"<rect x="3" y="2.5" width="10" height="12" rx="1.5" stroke="currentColor" stroke-width="1.3" fill="none"/><rect x="5.5" y="1" width="5" height="3" rx="1" fill="currentColor"/>"#,
    "square.and.arrow.down": #"<path d="M5 5.5H3.5v9h9v-9H11M8 1.5V10M5.5 7.5L8 10l2.5-2.5" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "doc.on.doc": #"<rect x="5" y="4" width="9" height="11" rx="1.5" stroke="currentColor" stroke-width="1.3" fill="none"/><path d="M3 12V2.8A1.3 1.3 0 0 1 4.3 1.5H10" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" fill="none"/>"#,
    "speaker.wave.2.fill": #"<path d="M1.8 6h2.6L8 3v10L4.4 10H1.8z" fill="currentColor"/><path d="M10.5 5.6a3.4 3.4 0 0 1 0 4.8M12.6 3.6a6.2 6.2 0 0 1 0 8.8" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" fill="none"/>"#,
    "text.viewfinder": #"<path d="M1.5 5V2.8A1.3 1.3 0 0 1 2.8 1.5H5M11 1.5h2.2a1.3 1.3 0 0 1 1.3 1.3V5M14.5 11v2.2a1.3 1.3 0 0 1-1.3 1.3H11M5 14.5H2.8a1.3 1.3 0 0 1-1.3-1.3V11M4.5 5.5h7M4.5 8h7M4.5 10.5h4.5" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" fill="none"/>"#,
    "arrow.triangle.2.circlepath": #"<path d="M2.5 7.2A5.6 5.6 0 0 1 12.6 4.6M13.5 8.8A5.6 5.6 0 0 1 3.4 11.4" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" fill="none"/><path d="M10.4 4.8h2.4V2.4M5.6 11.2H3.2v2.4" stroke="currentColor" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "power": #"<path d="M4.6 4a5.6 5.6 0 1 0 6.8 0M8 1.5v6" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" fill="none"/>"#,
    "stop.fill": #"<rect x="3" y="3" width="10" height="10" rx="1.5" fill="currentColor"/>"#,
    "slider.horizontal.3": ##"<path d="M1.5 3.5h13M1.5 8h13M1.5 12.5h13" stroke="currentColor" stroke-width="1.2" stroke-linecap="round"/><circle cx="10.5" cy="3.5" r="1.7" fill="#2b2b2b" stroke="currentColor" stroke-width="1.2"/><circle cx="5" cy="8" r="1.7" fill="#2b2b2b" stroke="currentColor" stroke-width="1.2"/><circle cx="9" cy="12.5" r="1.7" fill="#2b2b2b" stroke="currentColor" stroke-width="1.2"/>"##,
    "doc.text": #"<path d="M4 1.5h5.5L13 5v9.5H4z" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" fill="none"/><path d="M6 7.5h5M6 9.8h5M6 12h3.5" stroke="currentColor" stroke-width="1.1" stroke-linecap="round"/>"#,
    "globe": #"<circle cx="8" cy="8" r="6.5" stroke="currentColor" stroke-width="1.2" fill="none"/><ellipse cx="8" cy="8" rx="3" ry="6.5" stroke="currentColor" stroke-width="1.2" fill="none"/><path d="M1.5 8h13" stroke="currentColor" stroke-width="1.2"/>"#,
    "chevron.right": #"<path d="M6 4l4 4-4 4" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "ellipsis": #"<circle cx="3" cy="8" r="1.4" fill="currentColor"/><circle cx="8" cy="8" r="1.4" fill="currentColor"/><circle cx="13" cy="8" r="1.4" fill="currentColor"/>"#,
    "cpu": #"<rect x="3.5" y="3.5" width="9" height="9" rx="1.8" stroke="currentColor" stroke-width="1.2" fill="none"/><rect x="6" y="6" width="4" height="4" rx=".8" stroke="currentColor" stroke-width="1.1" fill="none"/><path d="M5.8 3.5V1.5M10.2 3.5V1.5M5.8 14.5v-2M10.2 14.5v-2M3.5 5.8h-2M3.5 10.2h-2M14.5 5.8h-2M14.5 10.2h-2" stroke="currentColor" stroke-width="1.1" stroke-linecap="round"/>"#,
    "mic": #"<rect x="5.7" y="1.2" width="4.6" height="8.2" rx="2.3" stroke="currentColor" stroke-width="1.2" fill="none"/><path d="M3.5 7.5a4.5 4.5 0 0 0 9 0M8 12v2.5M5.8 14.5h4.4" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" fill="none"/>"#,
    "mic.badge.plus": #"<rect x="4" y="1" width="5" height="8.5" rx="2.5" fill="currentColor"/><path d="M2 7.5a4.5 4.5 0 0 0 5.5 4.4M6.5 12v3" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" fill="none"/><path d="M12 9v5M9.5 11.5h5" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>"#,
    "person.wave.2": #"<circle cx="5.5" cy="5" r="2.6" stroke="currentColor" stroke-width="1.2" fill="none"/><path d="M1.2 13.5c0-2.6 1.8-4.2 4.3-4.2s4.3 1.6 4.3 4.2z" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round" fill="none"/><path d="M10.8 3.4a3.6 3.6 0 0 1 0 4M13 2a6.4 6.4 0 0 1 0 6.8" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" fill="none"/>"#,
    "gauge": #"<path d="M3.2 12.8a6.5 6.5 0 1 1 9.6 0" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" fill="none"/><path d="M8 9l2.8-3.6" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/><circle cx="8" cy="9.2" r="1.2" fill="currentColor"/>"#,
    "translate": #"<rect x="1" y="1.5" width="9" height="8.5" rx="1.8" stroke="currentColor" stroke-width="1.2" fill="none"/><path d="M3.6 8l1.9-4.8L7.4 8M4.2 6.6h2.6" stroke="currentColor" stroke-width="1.1" stroke-linecap="round" stroke-linejoin="round" fill="none"/><path d="M11.8 6h1.4A1.8 1.8 0 0 1 15 7.8v5a1.8 1.8 0 0 1-1.8 1.8H8.6a1.8 1.8 0 0 1-1.8-1.8V11.8" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" fill="none"/><path d="M9 9.8h4M11 8.8v1M12.4 9.8c-.4 1.5-1.6 2.5-3.2 3M10 10.5c.5 1 1.5 1.9 2.7 2.3" stroke="currentColor" stroke-width="1" stroke-linecap="round" fill="none"/>"#,
    "play.fill": #"<path d="M4.5 2.8v10.4a.8.8 0 0 0 1.2.7l8-5.2a.8.8 0 0 0 0-1.4l-8-5.2a.8.8 0 0 0-1.2.7z" fill="currentColor"/>"#,
    "clock": #"<circle cx="8" cy="8" r="6.3" stroke="currentColor" stroke-width="1.5" fill="none"/><path d="M8 4.3V8H5.2" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "pip": #"<path d="M6 11.5H2.8A1.3 1.3 0 0 1 1.5 10.2V4a1.3 1.3 0 0 1 1.3-1.3h8.4A1.3 1.3 0 0 1 12.5 4v1.5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" fill="none"/><rect x="7.5" y="7.5" width="7" height="5.8" rx="1.3" stroke="currentColor" stroke-width="1.4" fill="none"/>"#,
    "gearshape.fill": #"<circle cx="8" cy="8" r="4" stroke="currentColor" stroke-width="3.4" fill="none"/><circle cx="8" cy="8" r="6.3" stroke="currentColor" stroke-width="2" stroke-dasharray="2.75 2.2" fill="none"/>"#,
    "questionmark": #"<path d="M5 5.2a3 3 0 1 1 4.3 2.7C8.3 8.4 8 9 8 10.3" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" fill="none"/><circle cx="8" cy="13.5" r="1.2" fill="currentColor"/>"#,
    "captions.bubble.fill": #"<path fill-rule="evenodd" d="M3 1.5h10A1.8 1.8 0 0 1 14.8 3.3v6.9A1.8 1.8 0 0 1 13 12H7.5l-3.2 2.8V12H3A1.8 1.8 0 0 1 1.2 10.2V3.3A1.8 1.8 0 0 1 3 1.5zM4 6v1.2h3.5V6zM8.7 6v1.2H12V6zM4 8.4v1.2h5V8.4z" fill="currentColor"/>"#,
    "xmark": #"<path d="M3.5 3.5l9 9M12.5 3.5l-9 9" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>"#,
    "keyboard.fill": #"<path fill-rule="evenodd" d="M2.5 3.5h11A1.5 1.5 0 0 1 15 5v6a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 1 11V5a1.5 1.5 0 0 1 1.5-1.5zM3 5.5v1.2h1.4V5.5zM5.9 5.5v1.2h1.4V5.5zM8.8 5.5v1.2h1.4V5.5zM11.6 5.5v1.2H13V5.5zM4.5 9v1.2h7V9z" fill="currentColor"/>"#,
    "key.fill": #"<path fill-rule="evenodd" d="M8 .8a3.9 3.9 0 0 0-1.5 7.5v5.5L8 15.4l1.9-1.9-1.2-1.3 1.2-1.3-1-1V8.3A3.9 3.9 0 0 0 8 .8zM8 2.7a1.2 1.2 0 1 1 0 2.4 1.2 1.2 0 0 1 0-2.4z" fill="currentColor"/>"#,
    "info": #"<circle cx="8" cy="2.8" r="1.5" fill="currentColor"/><path d="M6 6.5h2.3v7M5.5 13.5h5.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" fill="none"/>"#,
    "textformat": #"<path d="M1 12.5L4.5 3.5 8 12.5M2.2 9.5h4.6" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/><circle cx="11.8" cy="10" r="2.5" stroke="currentColor" stroke-width="1.4" fill="none"/><path d="M14.3 7.3v5.2" stroke="currentColor" stroke-width="1.4" stroke-linecap="round"/>"#,
    "macwindow.on.rectangle": #"<path d="M4 10.5H2.8A1.3 1.3 0 0 1 1.5 9.2V3.8a1.3 1.3 0 0 1 1.3-1.3h7.9A1.3 1.3 0 0 1 12 3.8V5" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" fill="none"/><rect x="5.5" y="6.5" width="9" height="7" rx="1.3" stroke="currentColor" stroke-width="1.4" fill="none"/><path d="M5.5 8.8h9" stroke="currentColor" stroke-width="1.4"/>"#,
    "rectangle.dashed.badge.record": #"<rect x="1.5" y="3" width="13" height="10" rx="1.5" stroke="currentColor" stroke-width="1.4" stroke-dasharray="2.4 1.6" fill="none"/><circle cx="11.5" cy="10.5" r="2.6" fill="currentColor"/>"#,
]

/// All drawings, including those the settings and tool figures add.
let icons = baseIcons.merging(settingsIcons) { base, _ in base }.merging(toolIcons) { base, _ in base }

final class SVG {
    private(set) var body: [String] = []
    /// Gradients and other definitions a figure adds besides the shared shadows.
    var definitions: [String] = []

    func add(_ element: String) { body.append(element) }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, radius: CGFloat, fill: String, opacity: CGFloat = 1, stroke: String? = nil, strokeOpacity: CGFloat = 1, filter: String? = nil) {
        var e = #"<rect x="\#(f(x))" y="\#(f(y))" width="\#(f(w))" height="\#(f(h))" rx="\#(f(radius))" fill="\#(fill)""#
        if opacity < 1 { e += #" fill-opacity="\#(Double(opacity))""# }
        if let stroke { e += #" stroke="\#(stroke)""# + (strokeOpacity < 1 ? #" stroke-opacity="\#(strokeOpacity)""# : "") }
        if let filter { e += #" filter="url(#\#(filter))""# }
        add(e + "/>")
    }

    /// Text whose line box is centered on `centerY`; returns its width.
    @discardableResult
    func text(_ s: String, x: CGFloat, centerY: CGFloat, _ style: Style, color: String, opacity: CGFloat = 1, anchorEnd: Bool = false) -> CGFloat {
        let font = style.font
        let baseline = centerY + (font.ascender + font.descender) / 2
        let w = width(s, style)
        let left = anchorEnd ? x - w : x
        add(#"<text x="\#(f(left))" y="\#(f(baseline))" font-size="\#(f(font.pointSize))" font-weight="\#(style.weight)" fill="\#(color)"\#(opacity < 1 ? #" fill-opacity="\#(Double(opacity))""# : "")>\#(xml(s))</text>"#)
        return w
    }

    func icon(_ name: String, x: CGFloat, centerY: CGFloat, size: CGFloat, color: String, opacity: CGFloat = 1) {
        guard let shape = icons[name] else { fail("no drawing for the symbol \(name)") }
        let scale = size / 16
        add(#"<g transform="translate(\#(f(x)) \#(f(centerY - size / 2))) scale(\#(scale))" color="\#(color)"\#(opacity < 1 ? #" opacity="\#(Double(opacity))""# : "")>\#(shape)</g>"#)
    }

    func document(width: CGFloat, height: CGFloat, title: String) -> String {
        """
        <svg xmlns="http://www.w3.org/2000/svg" role="img" width="\(f(width))" height="\(f(height))" viewBox="0 0 \(f(width)) \(f(height))" font-family="-apple-system, BlinkMacSystemFont, 'Helvetica Neue', 'Hiragino Sans', 'Noto Sans JP', Arial, sans-serif">
          <title>\(xml(title))</title>
          <defs>
            <filter id="window-shadow" x="-10%" y="-10%" width="120%" height="130%"><feDropShadow dx="0" dy="8" stdDeviation="10" flood-color="#000" flood-opacity="0.18"/></filter>
            <filter id="control-shadow" x="-20%" y="-20%" width="140%" height="160%"><feDropShadow dx="0" dy="1" stdDeviation="1" flood-color="#000" flood-opacity="0.12"/></filter>\(definitions.map { "\n    " + $0 }.joined())
          </defs>
          \(body.joined(separator: "\n  "))
        </svg>

        """
    }
}

// MARK: - Reading defaults

/// A default shortcut of Services/HotKeyService.swift, written the way
/// KeyCombo.displayString writes it: the modifiers, then the key, which HotKey
/// shows as its character, or as its name in capitals for a letter.
func defaultShortcut(_ name: String) -> String {
    let path = "Services/HotKeyService.swift"
    let text = source(path)
    let regex = try! NSRegularExpression(pattern: #"static let \#(name) = KeyCombo\(key: \.(\w+), modifiers: \[([^\]]*)\]\)"#)
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { fail("\(path) has no \(name)") }
    let key = String(text[Range(match.range(at: 1), in: text)!])
    let characters = ["space": "Space", "slash": "/", "period": ".", "comma": ",", "semicolon": ";", "quote": "'", "minus": "-", "equal": "="]
    return modifierSymbols(String(text[Range(match.range(at: 2), in: text)!])) + (characters[key] ?? key.uppercased())
}

/// Modifier symbols in the order the app writes them: ⌃⌥⇧⌘.
func modifierSymbols(_ text: String) -> String {
    [("control", "⌃"), ("option", "⌥"), ("shift", "⇧"), ("command", "⌘")]
        .filter { text.contains($0.0) }.map(\.1).joined()
}

// MARK: - Shared parts of the windows

let margin: CGFloat = 24
let titleBarHeight: CGFloat = 40
let panelWidth: CGFloat = 760
let panelTextHeight: CGFloat = 220
let panelFooterHeight: CGFloat = 68
let panelHeight = titleBarHeight + panelTextHeight + panelFooterHeight
let panelTextTop = margin + titleBarHeight
let panelFooterY = panelTextTop + panelTextHeight + panelFooterHeight / 2

/// The window buttons and the title.
func titleBar(_ svg: SVG, _ title: String) {
    let y = margin + titleBarHeight / 2
    for (index, color) in ["#ff5f57", "#febc2e", "#28c840"].enumerated() {
        svg.add(##"<circle cx="\##(f(margin + 19 + CGFloat(index) * 20))" cy="\##(f(y))" r="6" fill="\##(color)" stroke="#000" stroke-opacity="0.1"/>"##)
    }
    svg.text(title, x: margin + 84, centerY: y, .headline, color: Color.label)
}

/// One of the settings in a panel's title bar.
struct PanelValue {
    let icon: String
    let value: String
}

/// A panel's window: title, settings and the "more" button.
func panelWindow(_ svg: SVG, title: String, values: [PanelValue]) {
    svg.rect(margin, margin, panelWidth, panelHeight, radius: 12, fill: Color.window, stroke: "#000", strokeOpacity: 0.12, filter: "window-shadow")
    titleBar(svg, title)
    let y = margin + titleBarHeight / 2
    var end = margin + panelWidth - 12
    func capsule(_ width: CGFloat) {
        svg.rect(end - width, y - 13, width, 26, radius: 13, fill: Color.white, opacity: 0.75, stroke: "#000", strokeOpacity: 0.1)
    }
    capsule(26)
    svg.icon("ellipsis", x: end - 20, centerY: y, size: 14, color: Color.secondary)
    end -= 26 + 8
    for item in values.reversed() {
        let w = 9 + 14 + 6 + width(item.value, .body) + 6 + 9 + 9
        capsule(w)
        svg.icon(item.icon, x: end - w + 9, centerY: y, size: 14, color: Color.secondary)
        svg.text(item.value, x: end - w + 9 + 14 + 6, centerY: y, .body, color: Color.label)
        svg.icon("chevron.down", x: end - 9 - 9, centerY: y, size: 9, color: Color.secondary)
        end -= w + 8
    }
}

/// The sheet with the panel's text and its counts.
func panelSheet(_ svg: SVG, _ strings: Strings, text: String) {
    let left = margin + 10, sheetWidth = panelWidth - 20
    svg.rect(left, panelTextTop, sheetWidth, panelTextHeight, radius: 10, fill: Color.card, stroke: "#000", strokeOpacity: 0.1)
    guard !text.isEmpty else { return }
    let style = Style.text(15)
    let lineHeight = style.lineHeight + 6
    // Leave a little room for systems that draw text with other fonts.
    for (index, line) in wrap(text, style, limit: (sheetWidth - 36) * 0.98).enumerated() {
        svg.text(line, x: left + 18, centerY: panelTextTop + 14 + style.lineHeight / 2 + lineHeight * CGFloat(index), style, color: Color.label)
    }
    svg.text(countText(strings, text), x: left + sheetWidth - 14, centerY: panelTextTop + panelTextHeight - 17, .callout, color: Color.secondary, anchorEnd: true)
}

/// A button of a panel's bottom row. Draws from `x` to the right, or ending at
/// `right`; returns its two edges.
@discardableResult
func panelButton(_ svg: SVG, x: CGFloat? = nil, right: CGFloat? = nil, title: String, icon: String?, appTint: String? = nil,
                 isMain: Bool = false, hasMenu: Bool = false, isEnabled: Bool = true) -> (left: CGFloat, right: CGFloat) {
    let y = panelFooterY
    let style: Style = isMain ? .bodyMedium : .body
    let menuWidth: CGFloat = hasMenu ? 1 + 8 + 9 + 8 : 0
    let w = 11 + 16 + 6 + width(title, style) + 11 + menuWidth
    let left = x ?? (right! - w)
    let color = isMain ? Color.white : Color.label
    faded(svg, isEnabled ? 1 : 0.4) {
        svg.rect(left, y - 15, w, 30, radius: 8, fill: isMain ? Color.accent : "#000", opacity: isMain ? 1 : 0.06)
        if let appTint { appIcon(svg, x: left + 10, centerY: y, size: 17, tint: appTint) }
        if let icon { svg.icon(icon, x: left + 11, centerY: y, size: 15, color: color) }
        svg.text(title, x: left + 11 + 16 + 6, centerY: y, style, color: color)
        if hasMenu {
            let line = left + w - menuWidth
            svg.rect(line, y - 7.5, 1, 15, radius: 0, fill: color, opacity: isMain ? 0.3 : 0.15)
            svg.icon("chevron.down", x: line + 1 + 8, centerY: y, size: 9, color: color)
        }
    }
    return (left, left + w)
}

/// The round button in the middle of the bottom row.
func roundButton(_ svg: SVG, icon: String, color: String) {
    let cx = margin + panelWidth / 2
    svg.add(##"<circle cx="\##(f(cx))" cy="\##(f(panelFooterY))" r="22.5" fill="none" stroke="\##(color)" stroke-opacity="0.25" stroke-width="3"/>"##)
    svg.add(##"<circle cx="\##(f(cx))" cy="\##(f(panelFooterY))" r="19" fill="\##(color)"/>"##)
    svg.icon(icon, x: cx - 9, centerY: panelFooterY, size: 18, color: Color.white)
}

/// The translation button at the left of the bottom row.
func translateButton(_ svg: SVG, _ strings: Strings, isEnabled: Bool = true) {
    let title = strings.label("Translate to %@", in: translationView).replacingOccurrences(of: "%@", with: languages(strings).target)
    panelButton(svg, x: margin + 12, title: title, icon: "translate", hasMenu: true, isEnabled: isEnabled)
}

let translationView = "Views/Components/TranslationControls.swift"
let transcriptionView = "Views/FloatingWindow/TranscriptionFloatingView.swift"
let speechView = "Views/FloatingWindow/TTSFloatingView.swift"

/// "N chars / N words", counted as the panels count them.
func countText(_ strings: Strings, _ text: String) -> String {
    let view = "Views/Components/TextCountView.swift"
    return "\(text.count) \(strings.label("chars", in: view)) / \(TextStatistics.wordCount(text)) \(strings.label("words", in: view))"
}

/// A white symbol on a coloured tile, as the menu and Settings show.
func symbolTile(_ svg: SVG, _ icon: String, color: String, x: CGFloat, centerY: CGFloat) {
    svg.rect(x, centerY - 10.5, 21, 21, radius: 5.5, fill: color)
    svg.icon(icon, x: x + 4, centerY: centerY, size: 13, color: Color.white)
}

/// Keys drawn as on a keyboard; returns the width.
@discardableResult
func keyCap(_ svg: SVG, _ keys: String, x: CGFloat? = nil, right: CGFloat? = nil, centerY: CGFloat) -> CGFloat {
    let w = keyCapWidth(keys)
    let left = x ?? (right! - w)
    svg.rect(left, centerY - 11, w, 22, radius: 5, fill: Color.card, stroke: "#000", strokeOpacity: 0.16)
    svg.text(keys, x: left + 7, centerY: centerY, .calloutMedium, color: Color.label)
    return w
}

func keyCapWidth(_ keys: String) -> CGFloat { 7 + width(keys, .calloutMedium) + 7 }

/// The sound of the last seconds as bars; returns the width.
@discardableResult
func waveform(_ svg: SVG, bars: Int, x: CGFloat, centerY: CGFloat, color: String, opacity: CGFloat = 1) -> CGFloat {
    let levels: [CGFloat] = [0.1, 0.25, 0.6, 0.85, 0.5, 0.3, 0.7, 1, 0.75, 0.4, 0.15, 0.35, 0.8, 0.95, 0.55, 0.2, 0.45, 0.65]
    for index in 0..<bars {
        let height = 3 + 21 * levels[index % levels.count] * 0.8
        svg.rect(x + CGFloat(index) * 5, centerY - height / 2, 2.5, height, radius: 1.2, fill: color, opacity: opacity)
    }
    return CGFloat(bars) * 5 - 2.5
}

/// A neutral app icon: a tinted rounded square with a document glyph. It stands
/// for whatever app owns a window, without drawing any real app's icon.
func appIcon(_ svg: SVG, x: CGFloat, centerY: CGFloat, size: CGFloat, tint: String) {
    svg.rect(x, centerY - size / 2, size, size, radius: size * 0.22, fill: tint)
    svg.icon("doc.text", x: x + size * 0.15, centerY: centerY, size: size * 0.7, color: Color.white)
}

/// Draws `body` at reduced opacity, as a disabled control appears.
func faded(_ svg: SVG, _ opacity: CGFloat, _ body: () -> Void) {
    guard opacity < 1 else { return body() }
    svg.add(#"<g opacity="\#(opacity)">"#)
    body()
    svg.add("</g>")
}

// MARK: - Sample content

let languageNames = "Models/LanguageCode.swift"

/// The language the figures' speech is in, and the one it is translated into.
func languages(_ strings: Strings) -> (spoken: String, target: String) {
    strings.language == "ja"
        ? (caseValue("japanese", in: languageNames), caseValue("english", in: languageNames))
        : (caseValue("english", in: languageNames), caseValue("japanese", in: languageNames))
}

func sample(_ strings: Strings, en: String, ja: String) -> String {
    strings.language == "ja" ? ja : en
}

// MARK: - Panels

func transcriptionWindow(_ svg: SVG, _ strings: Strings) {
    panelWindow(svg, title: strings.label("Transcription", in: "\(settingsDirectory)/SettingsCategory.swift"), values: [
        PanelValue(icon: "globe", value: languages(strings).spoken),
        PanelValue(icon: "cpu", value: caseValue("macOS", in: "Services/RealtimeSTT/RealtimeSTTProtocol.swift")),
        PanelValue(icon: "mic", value: strings.label("Microphone", in: transcriptionView)),
    ])
}

func speechWindow(_ svg: SVG, _ strings: Strings) {
    panelWindow(svg, title: strings.label("Speech", in: "\(settingsDirectory)/SettingsCategory.swift"), values: [
        PanelValue(icon: "person.wave.2", value: strings.label("Auto (detect language)", in: "Services/TTS/MacOSTTS.swift")),
        PanelValue(icon: "cpu", value: caseValue("macOS", in: "Services/TTS/TTSProtocol.swift")),
        PanelValue(icon: "gauge", value: "1.0×"),
    ])
}

/// The transcription panel's bottom row while nothing is being recorded.
/// Returns the horizontal centre of the paste menu's arrow.
@discardableResult
func transcriptionFooter(_ svg: SVG, _ strings: Strings, destination: (name: String, tint: String)?, hasText: Bool = true) -> CGFloat {
    translateButton(svg, strings, isEnabled: hasText)
    roundButton(svg, icon: "mic.fill", color: Color.recording)
    let title = destination.map { strings.label("Paste into %@", in: transcriptionView).replacingOccurrences(of: "%@", with: $0.name) }
        ?? strings.label("Paste", in: transcriptionView)
    let paste = panelButton(svg, right: margin + panelWidth - 12, title: title, icon: destination == nil ? "doc.on.clipboard" : nil,
                            appTint: destination?.tint, isMain: hasText, hasMenu: true, isEnabled: hasText)
    panelButton(svg, right: paste.left - 8, title: strings.label("Copy", in: transcriptionView), icon: "doc.on.doc", isEnabled: hasText)
    return paste.right - 12.5
}

func speechFooter(_ svg: SVG, _ strings: Strings) {
    roundButton(svg, icon: "play.fill", color: Color.accent)
    let save = panelButton(svg, right: margin + panelWidth - 12, title: strings.label("Save", in: speechView), icon: "square.and.arrow.down")
    panelButton(svg, right: save.left - 8, title: strings.label("From Screen", in: speechView), icon: "text.viewfinder")
}

func panelDocument(_ svg: SVG, title: String, extraHeight: CGFloat = 0) -> String {
    svg.document(width: panelWidth + margin * 2, height: panelHeight + margin * 2 + extraHeight, title: title)
}

// MARK: - Figures

/// The transcription panel with a finished transcription.
func sttPanel(_ strings: Strings) -> String {
    let text = sample(strings,
        en: "SpeechDock turns what you say into text in any app. Choose a language, press the round button and speak. When you stop, paste the text into another app, copy it, or translate it first.",
        ja: "SpeechDock は、話した言葉を文字にします。言語を選び、丸いボタンを押して話してください。止めたら、ほかのアプリにペーストするか、コピーするか、先に翻訳できます。")
    let svg = SVG()
    transcriptionWindow(svg, strings)
    panelSheet(svg, strings, text: text)
    transcriptionFooter(svg, strings, destination: nil)
    return panelDocument(svg, title: strings.label("Transcription", in: "\(settingsDirectory)/SettingsCategory.swift"))
}

/// The speech panel with text ready to be read.
func ttsPanel(_ strings: Strings) -> String {
    let text = sample(strings,
        en: "Select text in any app and press the shortcut, and SpeechDock reads it aloud. You can also type or paste text here, take text from the screen, or save the speech as an audio file.",
        ja: "どのアプリでも、文章を選んでショートカットを押すと、SpeechDock が読み上げます。ここに入力やペーストもでき、画面の文字を取り込んだり、音声をファイルに保存したりもできます。")
    let svg = SVG()
    speechWindow(svg, strings)
    panelSheet(svg, strings, text: text)
    translateButton(svg, strings)
    speechFooter(svg, strings)
    return panelDocument(svg, title: strings.label("Speech", in: "\(settingsDirectory)/SettingsCategory.swift"))
}

/// The menu bar menu with nothing running.
func menuBar(_ strings: Strings) -> String {
    let menu = "App/StatusMenu.swift", commands = "App/AppCommand.swift"
    struct Item {
        let icon: String, color: String, title: String
        var keys = ""
        var hasSubmenu = false
    }
    func item(_ icon: String, _ color: String, _ key: String, keys: String = "", hasSubmenu: Bool = false) -> Item {
        let view = source(menu).contains("\"\(key)\"") ? menu : commands
        guard source(view).contains("\"\(icon)\"") else { fail("\(view) no longer shows the symbol \(icon)") }
        return Item(icon: icon, color: color, title: strings.label(key, in: view), keys: keys, hasSubmenu: hasSubmenu)
    }
    let groups: [[Item]] = [
        [item("mic.fill", Color.recording, "Transcription", keys: defaultShortcut("sttDefault")),
         item("mic.badge.plus", Color.recording, "Record with Floating Mic", keys: defaultShortcut("quickTranscriptionDefault")),
         item("waveform", Color.recording, "Transcribe Audio File..."),
         item("clock", Color.recording, "Transcription History", hasSubmenu: true)],
        [item("speaker.wave.2.fill", Color.accent, "Speak Selected Text", keys: defaultShortcut("ttsDefault")),
         item("text.viewfinder", Color.accent, "Speak Text on Screen...", keys: defaultShortcut("ocrDefault"))],
        [item("captions.bubble.fill", Color.violet, "Subtitles", keys: defaultShortcut("subtitleDefault")),
         item("pip", Color.violet, "Show Floating Mic")],
        [item("gearshape.fill", Color.slate, "Settings...", keys: "⌘,"),
         item("arrow.triangle.2.circlepath", Color.slate, "Check for Updates..."),
         item("questionmark", Color.slate, "SpeechDock Help")],
        [item("power", Color.slate, "Quit SpeechDock")],
    ]
    let rowHeight: CGFloat = 27, separator: CGFloat = 11, inset: CGFloat = 6
    let titleWidth = groups.joined().map { width($0.title, .body) }.max()!
    let keysWidth = groups.joined().map { width($0.keys, .body) }.max()!
    let menuWidth = 15 + 21 + 8 + titleWidth + 30 + keysWidth + 16
    let height = inset * 2 + CGFloat(groups.joined().count) * rowHeight + CGFloat(groups.count - 1) * separator
    let svg = SVG()
    svg.rect(margin, margin, menuWidth, height, radius: 12, fill: "#f6f6f6", stroke: "#000", strokeOpacity: 0.12, filter: "window-shadow")
    let left = margin + 15, right = margin + menuWidth - 16
    var y = margin + inset
    for (index, group) in groups.enumerated() {
        if index > 0 {
            svg.add(##"<path d="M\##(f(left)) \##(f(y + separator / 2))H\##(f(right))" stroke="#000" stroke-opacity="0.12"/>"##)
            y += separator
        }
        for item in group {
            let cy = y + rowHeight / 2
            symbolTile(svg, item.icon, color: item.color, x: left, centerY: cy)
            svg.text(item.title, x: left + 21 + 8, centerY: cy, .body, color: Color.label)
            svg.text(item.keys, x: right, centerY: cy, .body, color: Color.secondary, anchorEnd: true)
            if item.hasSubmenu { svg.icon("chevron.right", x: right - 10, centerY: cy, size: 11, color: Color.secondary) }
            y += rowHeight
        }
    }
    return svg.document(width: menuWidth + margin * 2, height: height + margin * 2, title: "SpeechDock")
}

/// Subtitles over a desktop while recording, with translation on.
func subtitleOverlay(_ strings: Strings) -> String {
    let view = "Views/Subtitle/SubtitleOverlayView.swift"
    let state = "App/AppState.swift"
    let fontSize = CGFloat(Double(defaultValue("subtitleFontSize", in: state))!)
    let textOpacity = CGFloat(Double(defaultValue("subtitleOpacity", in: state))!)
    let backgroundOpacity = CGFloat(Double(defaultValue("subtitleBackgroundOpacity", in: state))!)
    let language = languages(strings)
    let spoken = sample(strings, en: "Choose a language, press the round button and speak.", ja: "言語を選び、丸いボタンを押して話してください。")
    let translated = sample(strings, en: "言語を選び、丸いボタンを押して話してください。", ja: "Choose a language, press the round button and speak.")

    let canvasWidth: CGFloat = 1000, overlayWidth: CGFloat = 840
    let originalSize = fontSize * 0.7
    let overlayHeight = 16 + 24 + 8 + ceil(originalSize * 1.4) + 8 + ceil(fontSize * 1.3) + 16
    let canvasHeight = overlayHeight + 170
    let svg = SVG()
    svg.definitions.append(##"<linearGradient id="desktop" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2d3a5c"/><stop offset="0.6" stop-color="#6a5a72"/><stop offset="1" stop-color="#b98d72"/></linearGradient>"##)
    svg.rect(0, 0, canvasWidth, canvasHeight, radius: 0, fill: "url(#desktop)")
    svg.add(##"<path d="M0 \##(f(canvasHeight * 0.72)) C 300 \##(f(canvasHeight * 0.6)), 650 \##(f(canvasHeight * 0.66)), 1000 \##(f(canvasHeight * 0.8)) V \##(f(canvasHeight)) H 0 Z" fill="#26332b"/>"##)

    let left = (canvasWidth - overlayWidth) / 2, top = canvasHeight - overlayHeight - 40
    svg.rect(left, top, overlayWidth, overlayHeight, radius: 12, fill: "#000", opacity: backgroundOpacity)
    svg.rect(left + overlayWidth / 2 - 18, top + 6, 36, 4, radius: 2, fill: "#fff", opacity: 0.6)

    // Header: Close, Stop and the sound; translation and controls on the right
    let y = top + 16 + 12
    var x = left + 24
    svg.icon("xmark", x: x, centerY: y, size: 13, color: Color.white, opacity: 0.7)
    x += 13 + 12
    let stop = strings.label("Stop", in: view)
    let stopWidth = 10 + 11 + 6 + width(stop, .bodyMedium) + 10
    svg.rect(x, y - 12, stopWidth, 24, radius: 7, fill: Color.recording)
    svg.icon("stop.fill", x: x + 10, centerY: y, size: 12, color: Color.white)
    svg.text(stop, x: x + 10 + 11 + 6, centerY: y, .bodyMedium, color: Color.white)
    waveform(svg, bars: 16, x: x + stopWidth + 12, centerY: y, color: Color.white, opacity: 0.7)

    var end = left + overlayWidth - 24
    svg.icon("slider.horizontal.3", x: end - 14, centerY: y, size: 14, color: Color.white, opacity: 0.65)
    end -= 14 + 12
    for (index, value) in [language.target, caseValue("macOS", in: "Models/TranslationProvider.swift")].enumerated() {
        if index > 0 { end -= svg.text("→", x: end, centerY: y, .callout, color: Color.white, opacity: 0.3, anchorEnd: true) + 6 }
        svg.icon("chevron.down", x: end - 9, centerY: y, size: 9, color: Color.white, opacity: 0.6)
        end -= 9 + 4
        end -= svg.text(value, x: end, centerY: y, .calloutMedium, color: Color.white, opacity: 0.85, anchorEnd: true) + 6
    }
    svg.icon("translate", x: end - 15, centerY: y, size: 15, color: Color.white)

    // The spoken text, small, above its translation
    let originalY = top + 16 + 24 + 8 + ceil(originalSize * 1.4) / 2
    svg.text(spoken, x: left + 24, centerY: originalY, .sized(originalSize, .regular), color: "#fff", opacity: textOpacity * 0.6)
    let translatedY = originalY + ceil(originalSize * 1.4) / 2 + 8 + ceil(fontSize * 1.3) / 2
    svg.text(translated, x: left + 24, centerY: translatedY, .sized(fontSize, .medium), color: "#fff", opacity: textOpacity)
    return svg.document(width: canvasWidth, height: canvasHeight, title: strings.label("Subtitles", in: "App/AppCommand.swift"))
}

/// The initial value of a stored property, as in `var subtitleFontSize: Double = 28.0 {`.
func defaultValue(_ name: String, in path: String) -> String {
    let text = source(path)
    let regex = try! NSRegularExpression(pattern: #"var \#(name): \w+ = ([^\s{]+)"#)
    guard let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { fail("\(path) has no \(name)") }
    return String(text[Range(match.range(at: 1), in: text)!])
}

// MARK: - Output

typealias Figure = (name: String, draw: (Strings) -> String)

let panelFigures: [Figure] = [
    ("stt-panel", sttPanel),
    ("tts-panel", ttsPanel),
    ("menu-bar", menuBar),
    ("subtitle-overlay", subtitleOverlay),
]

/// Every figure; the settings and tool figures are drawn in their own files.
let figures = panelFigures + settingsFigures + toolFigures

@main
enum GenerateDocFigures {
    static func main() {
        let outputRoot = CommandLine.arguments.dropFirst().first ?? "docs/images"
        for language in ["en", "ja"] {
            let strings = Strings(language: language, table: localizedStrings(language))
            let directory = language == "en" ? outputRoot : "\(outputRoot)/\(language)"
            try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            for figure in figures {
                let path = "\(directory)/\(figure.name).svg"
                do {
                    try figure.draw(strings).write(toFile: path, atomically: true, encoding: .utf8)
                } catch {
                    fail("cannot write \(path): \(error.localizedDescription)")
                }
                print(path)
            }
        }
    }
}
