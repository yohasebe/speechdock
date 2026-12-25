import XCTest
@testable import SpeechDock

final class ServiceStatusMessageTests: XCTestCase {
    override func setUp() {
        super.setUp()
        URLProtocol.registerClass(BusyService.self)
    }

    override func tearDown() {
        URLProtocol.unregisterClass(BusyService.self)
        super.tearDown()
    }

    /// Every client explains a service that stays busy, rather than showing its raw answer.
    func testServiceStillBusyAfterTheRetriesIsExplained() async {
        let request = URLRequest(url: BusyService.url)
        async let speech = message { try await TTSAPIHelper.performRequest(request, providerName: "Test") }
        async let translation = message { try await TranslationAPIHelper.performRequest(request, providerName: "Test") }
        async let transcription = message { try await STTAPIHelper.performRequest(request, providerName: "Test") }

        let expected = ServiceStatusMessage.text(for: 429, body: nil)
        let messages = await [speech, translation, transcription]
        XCTAssertEqual(messages, [expected, expected, expected])
        XCTAssertFalse(expected.contains("429"))
    }

    func testOtherStatusKeepsTheAnswerOfTheService() {
        XCTAssertEqual(ServiceStatusMessage.text(for: 400, body: "Bad voice"), "HTTP 400: Bad voice")
        XCTAssertEqual(ServiceStatusMessage.text(for: 400, body: nil), "HTTP 400")
    }

    private func message(_ request: @escaping () async throws -> (Data, HTTPURLResponse)) async -> String? {
        do {
            _ = try await request()
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}

/// Answers its own address with "too many requests".
private final class BusyService: URLProtocol {
    static let url = URL(string: "https://busy.invalid/")!

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == url.host }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = HTTPURLResponse(url: Self.url, statusCode: 429, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data("raw answer".utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
