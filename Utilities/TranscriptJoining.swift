extension String {
    /// This transcript followed by the next part of it, with a space between them unless
    /// the text around the join is Chinese or Japanese, which put none between sentences.
    func followed(by next: String) -> String {
        let next = String(next.drop { $0 == " " })
        guard let last, let first = next.first else { return self + next }
        guard !last.isWhitespace, !first.isWhitespace, !last.isWrittenWithoutSpaces, !first.isWrittenWithoutSpaces else {
            return self + next
        }
        return self + " " + next
    }
}

private extension Character {
    /// Kana, Chinese characters, and full-width punctuation and forms
    var isWrittenWithoutSpaces: Bool {
        guard let value = unicodeScalars.first?.value else { return false }
        return [0x3000...0x30FF, 0x31F0...0x31FF, 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF,
                0xFF00...0xFFEF, 0x20000...0x323AF].contains { $0.contains(value) }
    }
}
