import Foundation
import AppKit

/// A text replacement rule
struct TextReplacementRule: Identifiable, Codable, Equatable {
    var id: UUID
    var find: String
    var replace: String
    var isEnabled: Bool

    init(id: UUID = UUID(), find: String = "", replace: String = "", isEnabled: Bool = true) {
        self.id = id
        self.find = find
        self.replace = replace
        self.isEnabled = isEnabled
    }
}

/// Built-in pattern types for automatic replacement
enum BuiltInPattern: String, CaseIterable, Codable {
    case url = "url"
    case email = "email"
    case filePath = "filePath"

    var displayName: String {
        switch self {
        case .url: return NSLocalizedString("URLs", comment: "Built-in pattern")
        case .email: return NSLocalizedString("Email Addresses", comment: "Built-in pattern")
        case .filePath: return NSLocalizedString("File Paths", comment: "Built-in pattern")
        }
    }

    var defaultReplacement: String {
        switch self {
        case .url: return " URL "
        case .email: return " Email "
        case .filePath: return " Path "
        }
    }

    /// Regex pattern for matching
    var regex: NSRegularExpression? {
        let pattern: String
        switch self {
        case .url:
            // Matches http://, https://, ftp:// URLs
            pattern = #"https?://[^\s<>\"\'\)\]]+|ftp://[^\s<>\"\'\)\]]+"#
        case .email:
            // Matches email addresses
            pattern = #"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}"#
        case .filePath:
            // Matches Unix-style paths (/path/to/file) and Windows-style paths (C:\path\to\file)
            pattern = #"(?:/[^\s:*?\"<>|]+(?:/[^\s:*?\"<>|]+)+)|(?:[A-Za-z]:\\[^\s:*?\"<>|]+(?:\\[^\s:*?\"<>|]+)*)"#
        }

        return try? NSRegularExpression(pattern: pattern, options: [])
    }
}

/// Settings for a built-in pattern
struct BuiltInPatternSetting: Codable, Equatable {
    var isEnabled: Bool
    var replacement: String

    init(isEnabled: Bool = false, replacement: String = "") {
        self.isEnabled = isEnabled
        self.replacement = replacement
    }
}

/// Export data structure containing both custom rules and built-in pattern settings
struct TextReplacementExportData: Codable {
    var customRules: [TextReplacementRule]
    var builtInPatterns: [String: BuiltInPatternSetting]

    init(customRules: [TextReplacementRule], builtInPatterns: [BuiltInPattern: BuiltInPatternSetting]) {
        self.customRules = customRules
        // Convert enum keys to strings for JSON encoding
        self.builtInPatterns = builtInPatterns.reduce(into: [:]) { result, pair in
            result[pair.key.rawValue] = pair.value
        }
    }
}

/// A match found in text that will be replaced
struct TextReplacementMatch: Equatable {
    let range: NSRange
    let originalText: String
    let replacementText: String
}

/// A text that replacements are made in, with the place of each one that is still there.
struct ReplacedText: Equatable {
    var text: String
    var marks: [TextReplacementMatch] = []

    static func ranges(of find: String, in text: String) -> [NSRange] {
        let string = text as NSString
        var ranges: [NSRange] = []
        var rest = NSRange(location: 0, length: string.length)
        while rest.length > 0 {
            let found = string.range(of: find, options: [], range: rest)
            guard found.location != NSNotFound, found.length > 0 else { break }
            ranges.append(found)
            rest = NSRange(location: NSMaxRange(found), length: string.length - NSMaxRange(found))
        }
        return ranges
    }

    /// Replaces the given parts of the text, which are in order and do not overlap.
    mutating func replace(_ ranges: [NSRange], with replacement: String) {
        guard !ranges.isEmpty else { return }
        let source = text as NSString
        let length = (replacement as NSString).length
        let result = NSMutableString()
        var made: [TextReplacementMatch] = []
        var end = 0
        for range in ranges {
            result.append(source.substring(with: NSRange(location: end, length: range.location - end)))
            if length > 0 {
                made.append(TextReplacementMatch(range: NSRange(location: result.length, length: length),
                                                 originalText: source.substring(with: range), replacementText: replacement))
            }
            result.append(replacement)
            end = NSMaxRange(range)
        }
        result.append(source.substring(from: end))

        // An earlier replacement stays marked unless this one changed part of it. Both lists are in order.
        var next = 0
        var shift = 0
        let kept = marks.compactMap { mark -> TextReplacementMatch? in
            while next < ranges.count, NSMaxRange(ranges[next]) <= mark.range.location {
                shift += length - ranges[next].length
                next += 1
            }
            if next < ranges.count, ranges[next].location < NSMaxRange(mark.range) { return nil }
            return mark.moved(by: shift)
        }
        text = result as String
        marks = (kept + made).sorted { $0.range.location < $1.range.location }
    }
}

/// The texts that edits led through, each with its replacements, so that undoing and redoing bring both back.
struct ReplacedTextStates {
    private(set) var current = ReplacedText(text: "")
    private var earlier: [ReplacedText] = []
    private var later: [ReplacedText] = []

    /// The text or its replacements were set from outside, which cannot be undone.
    mutating func set(_ state: ReplacedText) {
        current = state
    }

    mutating func edit(to state: ReplacedText) {
        guard state.text != current.text else { return set(state) }
        Self.add(current, to: &earlier)
        later = []
        current = state
    }

    private static func add(_ state: ReplacedText, to states: inout [ReplacedText]) {
        states.append(state)
        if states.count > 100 { states.removeFirst() }
    }

    /// An undo that takes several edits back at once passes the states between.
    mutating func undo(to text: String) -> [TextReplacementMatch] {
        Self.step(to: text, from: &earlier, leaving: &later, current: &current)
    }

    mutating func redo(to text: String) -> [TextReplacementMatch] {
        Self.step(to: text, from: &later, leaving: &earlier, current: &current)
    }

    private static func step(to text: String, from: inout [ReplacedText], leaving: inout [ReplacedText],
                             current: inout ReplacedText) -> [TextReplacementMatch] {
        add(current, to: &leaving)
        if let index = from.lastIndex(where: { $0.text == text }) {
            current = from[index]
            from.removeSubrange(index...)
        } else {
            // A text that was not passed has no replacements that are known to be its own
            current = ReplacedText(text: text)
        }
        return current.marks
    }
}

extension TextReplacementMatch {
    func moved(by shift: Int) -> TextReplacementMatch {
        TextReplacementMatch(range: NSRange(location: range.location + shift, length: range.length),
                             originalText: originalText, replacementText: replacementText)
    }
}

extension Array where Element == TextReplacementMatch {
    /// The marks whose replacement is still at its place in the text.
    func valid(in text: String) -> [TextReplacementMatch] {
        let string = text as NSString
        return filter { $0.range.location >= 0 && NSMaxRange($0.range) <= string.length && string.substring(with: $0.range) == $0.replacementText }
    }

    /// The marks after part of the text is replaced by a text of the given length. A mark that the change touches is gone.
    func afterEdit(of range: NSRange, newLength: Int) -> [TextReplacementMatch] {
        compactMap { mark in
            if NSMaxRange(mark.range) <= range.location { return mark }
            if mark.range.location >= NSMaxRange(range) { return mark.moved(by: newLength - range.length) }
            return nil
        }
    }

    /// The marks of a text that was added to the end of another, at their place in the whole.
    /// The whole may have lost the white space around the added text.
    func moved(from part: String, intoEndOf whole: String) -> [TextReplacementMatch] {
        let core = part.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !core.isEmpty else { return [] }
        let kept = (part as NSString).range(of: core)
        let place = (whole as NSString).range(of: core, options: .backwards).location
        guard place != NSNotFound else { return [] }
        // A replacement that reaches into the lost white space is marked where it is left
        return compactMap { mark -> TextReplacementMatch? in
            let range = NSIntersectionRange(mark.range, kept)
            guard range.length > 0 else { return nil }
            return TextReplacementMatch(range: NSRange(location: range.location + place - kept.location, length: range.length),
                                        originalText: mark.originalText, replacementText: (part as NSString).substring(with: range))
        }.valid(in: whole)
    }
}

/// Service for managing text replacement rules
@MainActor
final class TextReplacementService: ObservableObject {
    static let shared = TextReplacementService()

    @Published private(set) var rules: [TextReplacementRule] = []
    @Published private(set) var builtInSettings: [BuiltInPattern: BuiltInPatternSetting] = [:]

    private let storageKey = "textReplacementRules"
    private let builtInStorageKey = "textReplacementBuiltInPatterns"
    private let fileManager = FileManager.default

    private init() {
        loadRules()
        loadBuiltInSettings()
    }

    // MARK: - Built-in Pattern Management

    func isBuiltInPatternEnabled(_ pattern: BuiltInPattern) -> Bool {
        builtInSettings[pattern]?.isEnabled ?? false
    }

    func builtInPatternReplacement(_ pattern: BuiltInPattern) -> String {
        builtInSettings[pattern]?.replacement ?? pattern.defaultReplacement
    }

    func setBuiltInPatternEnabled(_ pattern: BuiltInPattern, enabled: Bool) {
        if builtInSettings[pattern] == nil {
            builtInSettings[pattern] = BuiltInPatternSetting(
                isEnabled: enabled,
                replacement: pattern.defaultReplacement
            )
        } else {
            builtInSettings[pattern]?.isEnabled = enabled
        }
        saveBuiltInSettings()
    }

    func setBuiltInPatternReplacement(_ pattern: BuiltInPattern, replacement: String) {
        if builtInSettings[pattern] == nil {
            builtInSettings[pattern] = BuiltInPatternSetting(
                isEnabled: false,
                replacement: replacement
            )
        } else {
            builtInSettings[pattern]?.replacement = replacement
        }
        saveBuiltInSettings()
    }

    // MARK: - Rule Management

    func addRule(_ rule: TextReplacementRule = TextReplacementRule()) {
        rules.append(rule)
        saveRules()
    }

    func removeRule(at index: Int) {
        guard index >= 0 && index < rules.count else { return }
        rules.remove(at: index)
        saveRules()
    }

    func removeRules(at offsets: IndexSet) {
        rules.remove(atOffsets: offsets)
        saveRules()
    }

    func updateRule(_ rule: TextReplacementRule) {
        if let index = rules.firstIndex(where: { $0.id == rule.id }) {
            rules[index] = rule
            saveRules()
        }
    }

    func moveRules(from source: IndexSet, to destination: Int) {
        rules.move(fromOffsets: source, toOffset: destination)
        saveRules()
    }

    // MARK: - Text Replacement

    /// Apply all enabled replacement rules to the given text
    func applyReplacements(to text: String) -> String {
        replacing(in: text).text
    }

    /// The text with all enabled replacement rules applied, and where each replacement is in it.
    func replacing(in text: String) -> ReplacedText {
        var result = ReplacedText(text: text)

        // Built-in patterns first, then the custom rules, each on the result of the one before
        for pattern in BuiltInPattern.allCases {
            guard isBuiltInPatternEnabled(pattern), let regex = pattern.regex else { continue }
            let whole = NSRange(location: 0, length: (result.text as NSString).length)
            result.replace(regex.matches(in: result.text, range: whole).map(\.range), with: builtInPatternReplacement(pattern))
        }
        for rule in rules where rule.isEnabled && !rule.find.isEmpty {
            result.replace(ReplacedText.ranges(of: rule.find, in: result.text), with: rule.replace)
        }
        return result
    }

    /// Find all matches in the text and return their ranges with replacement info
    func findMatches(in text: String) -> [TextReplacementMatch] {
        var matches: [TextReplacementMatch] = []
        let nsString = text as NSString

        // Find built-in pattern matches first
        for pattern in BuiltInPattern.allCases {
            guard isBuiltInPatternEnabled(pattern),
                  let regex = pattern.regex else { continue }

            let replacement = builtInPatternReplacement(pattern)
            let fullRange = NSRange(location: 0, length: nsString.length)

            regex.enumerateMatches(in: text, options: [], range: fullRange) { result, _, _ in
                guard let matchRange = result?.range else { return }
                let originalText = nsString.substring(with: matchRange)

                matches.append(TextReplacementMatch(
                    range: matchRange,
                    originalText: originalText,
                    replacementText: replacement
                ))
            }
        }

        // Find custom rule matches
        for rule in rules where rule.isEnabled && !rule.find.isEmpty {
            var searchRange = NSRange(location: 0, length: nsString.length)

            while searchRange.location < nsString.length {
                let foundRange = nsString.range(of: rule.find, options: [], range: searchRange)

                if foundRange.location == NSNotFound {
                    break
                }

                matches.append(TextReplacementMatch(
                    range: foundRange,
                    originalText: rule.find,
                    replacementText: rule.replace
                ))

                // Move search range past this match
                searchRange.location = foundRange.location + foundRange.length
                searchRange.length = nsString.length - searchRange.location
            }
        }

        // Sort by location
        matches.sort { $0.range.location < $1.range.location }

        return matches
    }

    // MARK: - Persistence

    private func loadRules() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            rules = []
            return
        }

        do {
            rules = try JSONDecoder().decode([TextReplacementRule].self, from: data)
        } catch {
            dprint("TextReplacementService: Failed to load rules: \(error)")

            rules = []
        }
    }

    private func saveRules() {
        do {
            let data = try JSONEncoder().encode(rules)
            UserDefaults.standard.set(data, forKey: storageKey)
        } catch {
            dprint("TextReplacementService: Failed to save rules: \(error)")

        }
    }

    private func loadBuiltInSettings() {
        guard let data = UserDefaults.standard.data(forKey: builtInStorageKey) else {
            // Initialize with defaults
            builtInSettings = [:]
            return
        }

        do {
            let decoded = try JSONDecoder().decode([String: BuiltInPatternSetting].self, from: data)
            builtInSettings = [:]
            for (key, value) in decoded {
                if let pattern = BuiltInPattern(rawValue: key) {
                    builtInSettings[pattern] = value
                }
            }
        } catch {
            dprint("TextReplacementService: Failed to load built-in settings: \(error)")

            builtInSettings = [:]
        }
    }

    private func saveBuiltInSettings() {
        let encoded: [String: BuiltInPatternSetting] = builtInSettings.reduce(into: [:]) { result, pair in
            result[pair.key.rawValue] = pair.value
        }

        do {
            let data = try JSONEncoder().encode(encoded)
            UserDefaults.standard.set(data, forKey: builtInStorageKey)
        } catch {
            dprint("TextReplacementService: Failed to save built-in settings: \(error)")

        }
    }

    // MARK: - Export / Import

    /// Export rules and built-in pattern settings to a JSON file
    func exportRules() {
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [.json]
        savePanel.nameFieldStringValue = "TextReplacementRules.json"
        savePanel.title = NSLocalizedString("Export Text Replacement Rules", comment: "Export save panel title")
        savePanel.message = NSLocalizedString("Choose a location to save the rules", comment: "Export save panel message")

        WindowPresentation.panel(savePanel) { [weak self] response in
            guard response == .OK, let url = savePanel.url, let self = self else { return }

            do {
                let exportData = TextReplacementExportData(
                    customRules: self.rules,
                    builtInPatterns: self.builtInSettings
                )

                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                let data = try encoder.encode(exportData)
                try data.write(to: url)
                dprint("TextReplacementService: Exported \(self.rules.count) rules and \(self.builtInSettings.count) built-in settings to \(url.path)")

            } catch {
                dprint("TextReplacementService: Failed to export rules: \(error)")

            }
        }
    }

    /// Import rules and built-in pattern settings from a JSON file (merges with existing)
    func importRules(merge: Bool = true) {
        let openPanel = NSOpenPanel()
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.title = NSLocalizedString("Import Text Replacement Rules", comment: "Import open panel title")
        openPanel.message = NSLocalizedString("Select a JSON file to import", comment: "Import open panel message")

        WindowPresentation.panel(openPanel) { [weak self] response in
            guard response == .OK, let url = openPanel.url, let self = self else { return }

            do {
                let data = try Data(contentsOf: url)

                // Try new format first (with built-in patterns)
                if let exportData = try? JSONDecoder().decode(TextReplacementExportData.self, from: data) {
                    self.importExportData(exportData, merge: merge)
                    return
                }

                // Fall back to old format (just rules array) for backward compatibility
                let importedRules = try JSONDecoder().decode([TextReplacementRule].self, from: data)
                self.importCustomRules(importedRules, merge: merge)

            } catch {
                dprint("TextReplacementService: Failed to import rules: \(error)")

            }
        }
    }

    /// Import from new export format (with built-in patterns)
    private func importExportData(_ exportData: TextReplacementExportData, merge: Bool) {
        // Import custom rules
        importCustomRules(exportData.customRules, merge: merge)

        // Import built-in pattern settings
        for (key, setting) in exportData.builtInPatterns {
            if let pattern = BuiltInPattern(rawValue: key) {
                builtInSettings[pattern] = setting
            }
        }
        saveBuiltInSettings()
        dprint("TextReplacementService: Imported \(exportData.customRules.count) rules and \(exportData.builtInPatterns.count) built-in settings")

    }

    /// Import custom rules only
    private func importCustomRules(_ importedRules: [TextReplacementRule], merge: Bool) {
        if merge {
            // Merge: add imported rules that don't already exist (by find text)
            let existingFinds = Set(self.rules.map { $0.find })
            for var rule in importedRules {
                if !existingFinds.contains(rule.find) {
                    rule.id = UUID() // Assign new ID to avoid conflicts
                    self.rules.append(rule)
                }
            }
        } else {
            // Replace: clear existing rules and use imported ones
            self.rules = importedRules.map { rule in
                var newRule = rule
                newRule.id = UUID() // Assign new IDs
                return newRule
            }
        }

        self.saveRules()
        dprint("TextReplacementService: Imported \(importedRules.count) custom rules")

    }

    /// Clear all rules
    func clearAllRules() {
        rules.removeAll()
        saveRules()
    }
}
