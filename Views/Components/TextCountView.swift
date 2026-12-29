import SwiftUI

/// Displays character and word count for panel text areas
struct TextCountView: View {
    let text: String

    private var charCount: Int {
        text.count
    }

    private var wordCount: Int {
        TextStatistics.wordCount(text)
    }

    var body: some View {
        let chars = charCount == 1 ? NSLocalizedString("char", comment: "One character") : NSLocalizedString("chars", comment: "Character count label")
        let words = wordCount == 1 ? NSLocalizedString("word", comment: "One word") : NSLocalizedString("words", comment: "Word count label")
        Text("\(charCount) \(chars) / \(wordCount) \(words)")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize()
    }
}
