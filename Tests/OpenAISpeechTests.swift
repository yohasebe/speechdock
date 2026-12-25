import XCTest
@testable import SpeechDock

final class SpeechPartsTests: XCTestCase {
    private func squeezed(_ text: String) -> String { text.filter { !$0.isWhitespace } }

    func testPartsKeepTheWholeTextInOrderWithinTheLimit() {
        let sentence = "The river runs past the old mill and on towards the sea. "
        let english = String(repeating: sentence, count: 40)
        let japanese = String(repeating: "川は古い水車小屋の横を流れ、海へ向かいます。", count: 60)
        for text in [english, japanese, String(repeating: "あ", count: 1200)] {
            for startShort in [true, false] {
                let parts = SpeechParts.split(text, startShort: startShort)
                XCTAssertEqual(squeezed(parts.joined()), squeezed(text))
                XCTAssertTrue(parts.allSatisfy { $0.utf16.count <= SpeechParts.limit })
            }
        }
    }

    func testShortTextIsOnePartAndBlankTextIsNone() {
        XCTAssertEqual(SpeechParts.split("  Hello there.\n"), ["Hello there."])
        XCTAssertEqual(SpeechParts.split(" \n\n "), [])
    }

    func testStartShortBeginsWithAShortPartAndGrows() {
        let text = String(repeating: "今日は天気がいいです。", count: 80)
        let sizes = SpeechParts.split(text, startShort: true).map(\.utf16.count)
        XCTAssertLessThanOrEqual(sizes[0], SpeechParts.firstLimitCJK)
        XCTAssertLessThanOrEqual(sizes[1], SpeechParts.firstLimitCJK * 2)
        XCTAssertGreaterThan(sizes[3], sizes[0])
    }

    func testCutsAtTheStrongestPauseAndNotInsideAddressesNumbersOrAbbreviations() {
        let first = String(repeating: "a", count: 200) + "."
        let rest = String(repeating: "b", count: 150) + ". " + String(repeating: "c", count: 300)
        XCTAssertEqual(SpeechParts.split(first + "\n\n" + rest).first, first)

        let filler = String(repeating: "word ", count: 80)
        for kept in ["https://example.com/a,b;c", "1,000,000.25", "Dr. Smith"] {
            let parts = SpeechParts.split(filler + kept + " " + filler)
            XCTAssertTrue(parts.contains { $0.contains(kept) }, kept)
        }
    }

    func testWithoutPausesItIsCutBetweenWordsNumbersAndAddresses() {
        let english = String(repeating: "word ", count: 31)
        for kept in ["elephant", "1,000,000.25", "https://example.com/path"] {
            let parts = SpeechParts.split(english + kept + String(repeating: " word", count: 100), startShort: true)
            XCTAssertGreaterThan(parts.count, 1)
            XCTAssertTrue(parts.contains { $0.contains(kept) }, kept)
        }
        let japanese = String(repeating: "あ", count: 57) + "12:34:56に出発します" + String(repeating: "い", count: 60)
        XCTAssertTrue(SpeechParts.split(japanese, startShort: true).contains { $0.contains("12:34:56") })
        let wide = String(repeating: "word ", count: 30) + "１２：３４：５６" + String(repeating: " word", count: 100)
        XCTAssertTrue(SpeechParts.split(wide, startShort: true).contains { $0.contains("１２：３４：５６") })
    }

    func testAShortStartGrowsToReachAPause() {
        let first = "この文章は最初の区切りの上限より少し長いけれども途中に切れ目がありません。"
        XCTAssertGreaterThan(first.count, SpeechParts.firstLimitCJK)
        XCTAssertEqual(SpeechParts.split(first + String(repeating: "次の文です。", count: 30), startShort: true).first, first)
    }

    func testALongRunIsCutBetweenWholeCharacters() {
        let family = "👨‍👩‍👧‍👦"
        let parts = SpeechParts.split(String(repeating: family, count: 100))
        XCTAssertGreaterThan(parts.count, 1)
        XCTAssertTrue(parts.allSatisfy { $0.allSatisfy { String($0) == family } })
    }
}

final class OpenAISpeechTests: XCTestCase {
    private let audio = Data([1, 2, 3, 4])

    private func response(_ transcript: String, finish: String = "stop", data: Data? = nil) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["choices": [[
            "finish_reason": finish,
            "message": ["audio": ["data": (data ?? audio).base64EncodedString(), "transcript": transcript]]
        ]]])
    }

    /// Gives the responses in turn and counts the requests.
    private actor Service {
        private var responses: [Data]
        private(set) var requests = 0
        init(_ responses: [Data]) { self.responses = responses }
        func next() -> Data {
            requests += 1
            return responses.removeFirst()
        }
    }

    private func read(_ part: String, _ service: Service) async throws -> Data? {
        let request = try OpenAISpeech.request(for: part, voice: "alloy", format: .pcm16, apiKey: "test")
        return try await OpenAISpeech.read(part, request: request) { _ in await service.next() }
    }

    func testRequestPutsTheTextAfterTheLabel() throws {
        let request = try OpenAISpeech.request(for: "Hi.", voice: "marin", format: .mp3, apiKey: "test")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
        XCTAssertEqual(body["model"] as? String, OpenAISpeech.model)
        XCTAssertEqual(body["store"] as? Bool, false)
        XCTAssertEqual(body["audio"] as? [String: String], ["voice": "marin", "format": "mp3"])
        let messages = try XCTUnwrap(body["messages"] as? [[String: String]])
        XCTAssertEqual(messages.last, ["role": "user", "content": "Text to read:\nHi."])
    }

    func testFaithfulReadingIgnoresWidthCaseAndMarks() {
        XCTAssertTrue(OpenAISpeech.isFaithful("Read this, please. $2.50", to: "Read **this**, please: $2.50!"))
        XCTAssertTrue(OpenAISpeech.isFaithful("120円です", to: "１２０円です。"))
        XCTAssertTrue(OpenAISpeech.isFaithful("Thanks!", to: "Thanks ❤️"))
        XCTAssertTrue(OpenAISpeech.isFaithful("a.", to: "A"))
    }

    func testAnswersPrefacesAndMissingEndsAreNotFaithful() {
        XCTAssertFalse(OpenAISpeech.isFaithful("Hi there! How can I help you today?", to: "Hi."))
        XCTAssertFalse(OpenAISpeech.isFaithful("", to: "Hello."))
        XCTAssertFalse(OpenAISpeech.isFaithful("a", to: "B"))
        let long = (1...12).map { "Sentence number \($0) talks about a different river and its quiet banks." }
            .joined(separator: " ")
        XCTAssertTrue(OpenAISpeech.isFaithful(long, to: long))
        XCTAssertFalse(OpenAISpeech.isFaithful("Okay, here it is. " + long, to: long))
        XCTAssertFalse(OpenAISpeech.isFaithful(String(long.dropLast(45)), to: long))
    }

    func testAChangedNumberIsNotFaithful() {
        XCTAssertFalse(OpenAISpeech.isFaithful("The value is 314 today.", to: "The value is 3.14 today."))
        XCTAssertFalse(OpenAISpeech.isFaithful("The price is 900 dollars today.", to: "The price is 100 dollars today."))
        XCTAssertFalse(OpenAISpeech.isFaithful("The value is 3142 today.", to: "The value is 3.142 today."))
        XCTAssertFalse(OpenAISpeech.isFaithful("The stone weighs 1 kg according to the label.",
                                               to: "The stone weighs 2 kg according to the label."))
        XCTAssertFalse(OpenAISpeech.isFaithful("本日の気温は20度で、明日の気温は10度になる見込みです。",
                                               to: "本日の気温は10度で、明日の気温は20度になる見込みです。"))
    }

    func testOtherWaysToWriteANumberAreFaithful() {
        let before = "This passage begins with a sentence that has no numbers in it at all. "
        let rest = " The rest of this passage is read exactly as it is written, from its beginning to its very end."
        for (written, heard) in [
            ("It costs 1,000 dollars.", "It costs 1000 dollars."),
            ("We meet at 09:30 tomorrow.", "We meet at 9:30 tomorrow."),
            ("It was sold in nineteen ninety-nine.", "It was sold in 1999."),
            ("It opened on the first of May.", "It opened on the 1st of May."),
            ("It cost $5,000,000 in the end.", "It cost $5 million in the end."),
            ("Choose 5, 100 or 200.", "Choose 5 100 or 200.")
        ] {
            XCTAssertTrue(OpenAISpeech.isFaithful(before + heard + rest, to: before + written + rest), heard)
        }
        XCTAssertTrue(OpenAISpeech.isFaithful("Das kostet 1000 Euro im Jahr.", to: "Das kostet 1.000 Euro im Jahr."))
        XCTAssertTrue(OpenAISpeech.isFaithful("Il y a 1000 personnes ici.", to: "Il y a 1 000 personnes ici."))
        XCTAssertTrue(OpenAISpeech.isFaithful("La empresa pagó por el edificio 5.000.000 de euros.",
                                              to: "La empresa pagó por el edificio 5 millones de euros."))
        XCTAssertTrue(OpenAISpeech.isFaithful("人口は35000人です。", to: "人口は3万5千人です。"))
        XCTAssertTrue(OpenAISpeech.isFaithful("العدد هو 34 في هذا النص", to: "العدد هو ٣٤ في هذا النص"))
    }

    func testNumbersInWordsAndOptionalVowelPointsAreFaithful() {
        XCTAssertTrue(OpenAISpeech.isFaithful("There are forty-two boats.", to: "There are 42 boats."))
        XCTAssertTrue(OpenAISpeech.isFaithful("There are 42 boats.", to: "There are forty-two boats."))
        XCTAssertTrue(OpenAISpeech.isFaithful("これは百二十円です。", to: "これは120円です。"))
        XCTAssertTrue(OpenAISpeech.isFaithful("forty-two", to: "42"))
        XCTAssertTrue(OpenAISpeech.isFaithful("نعم", to: "نَعَمْ"))
    }

    func testOnlyPunctuationIsNotSpeakable() {
        XCTAssertFalse(OpenAISpeech.isSpeakable("**--** 🎉"))
        XCTAssertTrue(OpenAISpeech.isSpeakable("- a"))
    }

    func testAMisreadPartIsAskedForOnceMore() async throws {
        let service = Service([try response("Sure! Here is a joke."), try response("Tell me nothing.")])
        let result = try await read("Tell me nothing.", service)
        XCTAssertEqual(result, audio)
        let requests = await service.requests
        XCTAssertEqual(requests, 2)
    }

    func testAPartMisreadTwiceIsGivenUp() async throws {
        let service = Service([try response("Hello.", finish: "length"), try response("Hello.", data: Data())])
        let result = try await read("Hello.", service)
        XCTAssertNil(result)
    }

    func testAFailedServiceIsNotAskedAgain() async throws {
        let request = try OpenAISpeech.request(for: "Hello.", voice: "alloy", format: .mp3, apiKey: "test")
        do {
            _ = try await OpenAISpeech.read("Hello.", request: request) { _ in throw TTSError.apiError("refused") }
            XCTFail("the failure is passed on")
        } catch TTSError.apiError(let message) {
            XCTAssertEqual(message, "refused")
        }
    }

    @MainActor
    func testRetiredModelMovesToTheCurrentOne() {
        let service = OpenAITTS()
        XCTAssertEqual(ModelSelection.resolve("gpt-4o-mini-tts-2025-12-15",
            availableIDs: service.availableModels().map(\.id), defaultID: service.defaultModelId), OpenAISpeech.model)
    }
}

final class MP3JoinerTests: XCTestCase {
    /// An MPEG-2 Layer III frame, 64 kbit/s at 24 kHz: 72 * 64000 / 24000 = 192 bytes.
    private func frame(_ fill: UInt8, mark: String? = nil) -> Data {
        var bytes = [0xFF, 0xF3, 0x84, 0xC4] + [UInt8](repeating: fill, count: 188)
        if let mark { bytes.replaceSubrange(13..<17, with: Array(mark.utf8)) }
        return Data(bytes)
    }

    func testJoinsAudioFramesWithoutTagsAndLengthInformation() {
        let tag = Data("ID3".utf8) + Data([4, 0, 0, 0, 0, 0, 5]) + Data(count: 5)
        let end = Data("TAG".utf8) + Data(count: 125)
        let first = tag + frame(0, mark: "Info") + frame(1)
        let second = frame(0, mark: "Xing") + frame(2) + end
        XCTAssertEqual(MP3Joiner.join([first, second, frame(3)]), frame(1) + frame(2) + frame(3))
    }

    func testAMarkElsewhereInTheAudioIsKept() {
        var bytes = [UInt8](frame(1))
        bytes.replaceSubrange(39..<43, with: Array("Info".utf8))
        let file = Data(bytes)
        XCTAssertEqual(MP3Joiner.join([file, file]), file + file)
    }

    func testASingleFileIsLeftAsItIs() {
        let file = frame(0, mark: "Info") + frame(1)
        XCTAssertEqual(MP3Joiner.join([file]), file)
        XCTAssertEqual(MP3Joiner.join([]), Data())
    }
}
