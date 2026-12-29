import XCTest
@testable import SpeechDock

final class TranscriptJoiningTests: XCTestCase {
    func testSpacesBetweenParts() {
        XCTAssertEqual("Hello.".followed(by: "How are you?"), "Hello. How are you?")
        XCTAssertEqual("Hello.".followed(by: " How are you?"), "Hello. How are you?")
        XCTAssertEqual("안녕하세요.".followed(by: "반갑습니다."), "안녕하세요. 반갑습니다.")
    }

    func testNoSpacesInJapaneseAndChinese() {
        XCTAssertEqual("こんにちは。".followed(by: "今日は火曜日です。"), "こんにちは。今日は火曜日です。")
        XCTAssertEqual("こんにちは。".followed(by: " 今日は火曜日です。"), "こんにちは。今日は火曜日です。")
        XCTAssertEqual("你好。".followed(by: "今天是星期二。"), "你好。今天是星期二。")
        XCTAssertEqual("はい。".followed(by: "OK"), "はい。OK")
    }

    func testEmptyPartsAndLineBreaks() {
        XCTAssertEqual("".followed(by: "Hello."), "Hello.")
        XCTAssertEqual("Hello.".followed(by: ""), "Hello.")
        XCTAssertEqual("Hello.\n".followed(by: "How are you?"), "Hello.\nHow are you?")
    }
}
