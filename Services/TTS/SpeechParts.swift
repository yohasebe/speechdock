import Foundation
import NaturalLanguage

/// Cuts a text to read aloud into parts, each short enough for one speech request.
/// Every part is a slice of the text as it is, cut where a reader would pause: at
/// the end of a paragraph, else of a sentence, else of a clause or line, else
/// between words.
enum SpeechParts {
    /// The longest part, in UTF-16 units.
    static let limit = 500
    /// The first part when playback starts before the rest is ready. Chinese,
    /// Japanese and Korean characters each take longer to say.
    static let firstLimit = 80
    static let firstLimitCJK = 30

    private static let closers = "[」』）)\\]】〉》\"'”’]*"
    private static let paragraph = regex("\\n[ \\t　]*\\n\\s*")
    private static let sentence = regex("[。！？!?]+\(closers)\\s*|\\.\(closers)\\s+")
    private static let clause = regex("[、，,;；：:][ \\t]*|\\n\\s*")
    /// Web addresses and numbers (3.14, 1,000) are never cut.
    private static let uncut = regex("(?:https?://|www\\.)[\\x21-\\x7E]+|[-+−]?\\d+(?:[.,:．，：]\\d+)*")
    private static let abbreviation = regex("\\b(?:Mr|Mrs|Ms|Dr|Prof|St|vs|etc|e\\.g|i\\.e|No|Fig|approx)\\.\\s+$")
    private static let cjk = regex("[\\p{Han}\\p{Hiragana}\\p{Katakana}\\p{Hangul}]")
    private static let letter = regex("\\p{L}")

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // The patterns are constants, so a failure is a programming error.
        try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }

    /// The parts of `text` in order, without the spaces at their edges.
    /// - Parameter startShort: make the first part short and let the following ones
    ///   grow, so that sound starts soon and each part is ready before it is needed.
    static func split(_ text: String, startShort: Bool = false) -> [String] {
        let source = text as NSString
        let kept = uncutRanges(in: source)
        let cuts = cuts(in: source, outside: kept)
        var size = startShort ? (isMostlyCJK(source) ? firstLimitCJK : firstLimit) : limit
        var parts: [String] = []
        var start = 0
        var nextCut = 0
        while start < source.length {
            while nextCut < cuts.count, cuts[nextCut].offset <= start { nextCut += 1 }
            // A longer part is better than one cut where nobody would pause
            let longest = min(size * 2, limit)
            let end = source.length - start <= size ? source.length
                : pause(in: cuts[nextCut...], from: start, limit: size)
                ?? cuts[nextCut...].first.map(\.offset).flatMap { $0 <= start + longest ? $0 : nil }
                ?? (source.length - start <= longest ? source.length : nil)
                ?? wordBoundary(in: source, from: start, limit: longest, outside: kept)
            let part = source.substring(with: NSRange(location: start, length: end - start))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !part.isEmpty {
                parts.append(part)
                size = min(size * 2, limit)
            }
            start = end
        }
        return parts
    }

    private static func isMostlyCJK(_ source: NSString) -> Bool {
        let start = NSRange(location: 0, length: min(200, source.length))
        let letters = letter.numberOfMatches(in: source as String, range: start)
        return cjk.numberOfMatches(in: source as String, range: start) * 2 > letters
    }

    private struct Cut {
        let offset: Int
        let strength: Int
    }

    private static func uncutRanges(in source: NSString) -> IndexSet {
        var kept = IndexSet()
        for match in uncut.matches(in: source as String, range: NSRange(location: 0, length: source.length)) {
            kept.insert(integersIn: match.range.location..<NSMaxRange(match.range))
        }
        return kept
    }

    /// The places the text may be cut after, in order.
    private static func cuts(in source: NSString, outside kept: IndexSet) -> [Cut] {
        let text = source as String
        let whole = NSRange(location: 0, length: source.length)
        var strengths: [Int: Int] = [:]
        for (pattern, strength) in [(paragraph, 3), (sentence, 2), (clause, 1)] {
            for match in pattern.matches(in: text, range: whole) where !kept.contains(match.range.location) {
                let end = NSMaxRange(match.range)
                if strength == 2 {
                    let before = NSRange(location: max(0, end - 12), length: min(12, end))
                    if abbreviation.firstMatch(in: text, range: before) != nil { continue }
                }
                strengths[end] = max(strengths[end] ?? 0, strength)
            }
        }
        return strengths.map { Cut(offset: $0.key, strength: $0.value) }.sorted { $0.offset < $1.offset }
    }

    /// The farthest cut of the strongest kind within the limit, preferring those past
    /// a third of it so that parts are not needlessly short.
    private static func pause(in cuts: ArraySlice<Cut>, from start: Int, limit: Int) -> Int? {
        let within = cuts.prefix { $0.offset <= start + limit }
        let far = within.filter { $0.offset >= start + limit / 3 }
        return (far.isEmpty ? Array(within) : far)
            .max { ($0.strength, $0.offset) < ($1.strength, $1.offset) }?.offset
    }

    /// The last place between words within the limit, outside addresses and numbers;
    /// inside a single longer word, the last whole character.
    private static func wordBoundary(in source: NSString, from start: Int, limit: Int, outside kept: IndexSet) -> Int {
        // An address or number that starts the part and is longer than the limit is cut like a word
        let end = start + limit
        if kept.contains(end), kept.contains(end - 1),
           let range = kept.rangeView(of: start..<(end + 1)).last, range.lowerBound > start {
            return range.lowerBound
        }
        let window = source.substring(with: NSRange(location: start, length: min(limit + 50, source.length - start)))
        let tokenizer = NLTokenizer(unit: .word)
        tokenizer.string = window
        let index = String.Index(utf16Offset: limit, in: window)
        let word = tokenizer.tokenRange(at: index).lowerBound.utf16Offset(in: window)
        if word > 0 { return start + word }
        let character = source.rangeOfComposedCharacterSequence(at: end)
        return character.location > start ? character.location : NSMaxRange(character)
    }
}
