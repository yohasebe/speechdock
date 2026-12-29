/// Texts of a panel that gave way to another feature, shown again one by one.
/// A text the user wrote is never dropped for another one; of the texts that can be
/// fetched again, such as a selection in another app, only the last is kept.
struct KeptTexts {
    private var items: [(text: String, isDraft: Bool)] = []

    mutating func keep(_ text: String, isDraft: Bool = true) {
        guard !text.isEmpty else { return }
        // The same text fetched from elsewhere stays the user's own.
        let isDraft = isDraft || items.contains { $0.text == text && $0.isDraft }
        items.removeAll { $0.text == text || (!isDraft && !$0.isDraft) }
        items.append((text, isDraft))
    }

    /// The text kept last, or an empty string.
    mutating func takeLast() -> (text: String, isDraft: Bool) {
        items.popLast() ?? ("", true)
    }

    /// Forgets the texts that can be fetched again.
    mutating func dropFetched() {
        items.removeAll { !$0.isDraft }
    }
}
