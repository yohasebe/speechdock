import XCTest
@testable import SpeechDock

@MainActor
final class APIKeyCheckTests: XCTestCase {
    private let key = "synthetic-key-0001"
    private let reference = "op://vault/item/field"
    private var reads: [String] = []
    private var validated: [String] = []

    private func makeCheck(_ result: ValidationResult = .valid) -> APIKeyCheck {
        APIKeyCheck(read: { self.reads.append($0); return .success("value") },
                    validate: { self.validated.append($0); return result })
    }

    func testOnlyInsertedTextCountsAsPasted() {
        XCTAssertTrue(APIKeyCheck.isPaste(from: "", to: key))
        XCTAssertTrue(APIKeyCheck.isPaste(from: "other-key-of-length", to: key))
        XCTAssertFalse(APIKeyCheck.isPaste(from: "synthetic-key-000", to: key))
        XCTAssertFalse(APIKeyCheck.isPaste(from: "synthetickey-0001", to: key))
        XCTAssertFalse(APIKeyCheck.isPaste(from: key, to: "synthetic"))
        XCTAssertFalse(APIKeyCheck.isPaste(from: key, to: ""))
    }

    func testPastedKeyIsSentOnlyWhenAsked() async {
        let check = makeCheck()
        check.textChanged(from: "", to: key, savedValue: "")
        await Task.yield()
        guard case .idle = check.phase else { return XCTFail("idle") }
        XCTAssertEqual(validated, [])
        guard case .valid = await check.result(for: key) else { return XCTFail("valid") }
        guard case .valid = await check.result(for: key) else { return XCTFail("valid") }
        XCTAssertEqual(validated, [key], "a key found to work is not sent again")
    }

    func testPastedReferenceIsReadButItsValueIsNotSent() async {
        let check = makeCheck()
        check.textChanged(from: "", to: "\"\(reference)\"", savedValue: "")
        guard case .waitingFor1Password = check.phase else { return XCTFail("waiting") }
        for _ in 0..<5 { await Task.yield() }
        guard case .read = check.phase else { return XCTFail("read") }
        XCTAssertEqual(reads, [reference])
        XCTAssertEqual(validated, [])
        _ = await check.result(for: reference)
        XCTAssertEqual(reads, [reference], "the value read is used")
        XCTAssertEqual(validated, ["value"])
    }

    func testTypedOrSavedReferenceIsNotRead() async {
        let check = makeCheck()
        check.textChanged(from: "op://vault/item/fiel", to: reference, savedValue: "")
        check.textChanged(from: "", to: reference, savedValue: reference)
        await Task.yield()
        guard case .idle = check.phase else { return XCTFail("idle") }
        XCTAssertEqual(reads, [])
        _ = await check.result(for: reference)
        XCTAssertEqual(reads, [reference])
    }

    func testMalformedReferenceNeverReaches1Password() async {
        let check = makeCheck()
        check.textChanged(from: "", to: "op://only-a-vault", savedValue: "")
        guard case .done(.invalid) = check.phase else { return XCTFail("invalid") }
        guard case .invalid = await check.result(for: "op://only-a-vault") else { return XCTFail("invalid") }
        XCTAssertEqual(reads, [])
        XCTAssertEqual(validated, [])
    }

    func testChecksAskedForTogetherSendTheKeyOnce() async {
        let check = makeCheck()
        async let first = check.result(for: reference)
        async let second = check.result(for: reference)
        _ = await (first, second)
        XCTAssertEqual(reads, [reference])
        XCTAssertEqual(validated, ["value"])
    }

    func testFailedCheckIsTriedAgain() async {
        let check = makeCheck(.invalid("rejected"))
        _ = await check.result(for: key)
        _ = await check.result(for: key)
        XCTAssertEqual(validated, [key, key])
    }

    func testUnreadableReferenceIsReadAgainWhenAsked() async {
        let check = APIKeyCheck(read: { self.reads.append($0); return .failure(.notSignedIn) }, validate: { self.validated.append($0); return .valid })
        check.textChanged(from: "", to: reference, savedValue: "")
        for _ in 0..<5 { await Task.yield() }
        guard case .invalid = await check.result(for: reference) else { return XCTFail("invalid") }
        XCTAssertEqual(reads, [reference, reference])
        XCTAssertEqual(validated, [])
    }

    func testEditingDropsAResultOnItsWay() async {
        var answer: CheckedContinuation<Result<String, SecretReferenceFailure>, Never>?
        let asked = expectation(description: "1Password asked")
        let check = APIKeyCheck(read: { _ in await withCheckedContinuation { answer = $0; asked.fulfill() } },
                                validate: { self.validated.append($0); return .valid })
        check.textChanged(from: "", to: reference, savedValue: "")
        await fulfillment(of: [asked], timeout: 1)
        check.textChanged(from: reference, to: "", savedValue: "")
        answer?.resume(returning: .success("value"))
        for _ in 0..<5 { await Task.yield() }
        guard case .idle = check.phase else { return XCTFail("idle") }
        XCTAssertEqual(validated, [])
    }
}
