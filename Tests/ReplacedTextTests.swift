import XCTest
@testable import SpeechDock

final class ReplacedTextTests: XCTestCase {
    private func replaced(_ text: String, _ rules: [(String, String)]) -> ReplacedText {
        var result = ReplacedText(text: text)
        for (find, replacement) in rules {
            result.replace(ReplacedText.ranges(of: find, in: result.text), with: replacement)
        }
        return result
    }

    private func mark(_ location: Int, _ original: String, _ replacement: String) -> TextReplacementMatch {
        TextReplacementMatch(range: NSRange(location: location, length: (replacement as NSString).length),
                             originalText: original, replacementText: replacement)
    }

    func testEachReplacementIsMarkedWhereItEndsUp() {
        let result = replaced("a flower, a flower", [("flower", "rose")])
        XCTAssertEqual(result.text, "a rose, a rose")
        XCTAssertEqual(result.marks, [mark(2, "flower", "rose"), mark(10, "flower", "rose")])
    }

    func testTextThatOnlyLooksReplacedIsNotMarked() {
        let result = replaced("rose and flower", [("flower", "rose")])
        XCTAssertEqual(result.text, "rose and rose")
        XCTAssertEqual(result.marks, [mark(9, "flower", "rose")])
    }

    func testLaterRuleMovesEarlierMarks() {
        let result = replaced("xx cat", [("cat", "dog"), ("xx", "y")])
        XCTAssertEqual(result.text, "y dog")
        XCTAssertEqual(result.marks, [mark(0, "xx", "y"), mark(2, "cat", "dog")])
    }

    func testLaterRuleThatChangesAReplacementTakesItsMark() {
        let result = replaced("cat", [("cat", "dog"), ("do", "fro")])
        XCTAssertEqual(result.text, "frog")
        XCTAssertEqual(result.marks, [mark(0, "do", "fro")])
    }

    func testRemovedTextLeavesNoMark() {
        let result = replaced("um, yes", [("um, ", "")])
        XCTAssertEqual(result.text, "yes")
        XCTAssertEqual(result.marks, [])
    }

    func testMarksFollowAnEditBeforeThem() {
        let marks = [mark(2, "flower", "rose"), mark(10, "flower", "rose")]
        XCTAssertEqual(marks.afterEdit(of: NSRange(location: 0, length: 1), newLength: 3),
                       [mark(4, "flower", "rose"), mark(12, "flower", "rose")])
    }

    func testAnEditInsideAMarkRemovesIt() {
        let marks = [mark(2, "flower", "rose"), mark(10, "flower", "rose")]
        XCTAssertEqual(marks.afterEdit(of: NSRange(location: 3, length: 0), newLength: 1), [mark(11, "flower", "rose")])
        XCTAssertEqual(marks.afterEdit(of: NSRange(location: 6, length: 0), newLength: 1), [mark(2, "flower", "rose"), mark(11, "flower", "rose")])
    }

    func testOnlyMarksStillInTheTextAreValid() {
        let marks = [mark(2, "flower", "rose"), mark(10, "flower", "rose")]
        XCTAssertEqual(marks.valid(in: "a rose, a lily"), [mark(2, "flower", "rose")])
        XCTAssertEqual(marks.valid(in: "a"), [])
    }

    func testMarksMoveWithTextAddedToTheEnd() {
        let part = replaced(" a flower ", [("flower", "rose")])
        XCTAssertEqual(part.marks.moved(from: part.text, intoEndOf: "rose first\na rose"), [mark(13, "flower", "rose")])
        XCTAssertEqual(part.marks.moved(from: part.text, intoEndOf: "nothing of it"), [])
    }

    func testManyReplacementsOfTwoRulesKeepTheirPlaces() {
        let result = replaced(String(repeating: "ab", count: 2000), [("a", "AA"), ("b", "B")])
        XCTAssertEqual(result.text, String(repeating: "AAB", count: 2000))
        XCTAssertEqual(result.marks.count, 4000)
        XCTAssertEqual(result.marks.valid(in: result.text).count, 4000)
        XCTAssertEqual(result.marks[3998], mark(5997, "a", "AA"))
        XCTAssertEqual(result.marks[3999], mark(5999, "b", "B"))
    }

    func testMarksOfATextKeepTheirPlaceWhenItLosesTheSpacesAroundIt() {
        let opened = replaced("http://example.com", [("http://example.com", " URL ")])
        XCTAssertEqual(opened.marks.moved(from: opened.text, intoEndOf: "URL"),
                       [TextReplacementMatch(range: NSRange(location: 0, length: 3), originalText: "http://example.com", replacementText: "URL")])
    }

    func testAMarkKeepsWhatIsLeftOfItWhenWhiteSpaceIsLost() {
        let part = replaced("see http://example.com", [("http://example.com", " URL ")])
        XCTAssertEqual(part.text, "see  URL ")
        XCTAssertEqual(part.marks.moved(from: part.text, intoEndOf: "draft\nsee  URL"),
                       [TextReplacementMatch(range: NSRange(location: 10, length: 4), originalText: "http://example.com", replacementText: " URL")])
    }
}
