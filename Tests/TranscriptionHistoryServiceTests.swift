import XCTest
@testable import SpeechDock

@MainActor
final class TranscriptionHistoryServiceTests: XCTestCase {
    private var directory: URL!
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() async throws {
        suite = "TranscriptionHistoryServiceTests.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        try FileManager.default.removeItem(at: directory)
    }

    private func makeService() -> TranscriptionHistoryService {
        TranscriptionHistoryService(defaults: defaults, directory: directory)
    }

    func testKeepsTheNewestUpToTheLimit() throws {
        let service = makeService()
        XCTAssertEqual(service.limit, TranscriptionHistoryService.defaultLimit)
        for number in 1...30 { try service.addEntry(text: "Text \(number)", provider: "macOS") }
        XCTAssertEqual(service.allEntries.count, 25)
        XCTAssertEqual(service.allEntries.first?.text, "Text 30")

        try service.setLimit(10)
        XCTAssertEqual(service.allEntries.last?.text, "Text 21")
        let reopened = makeService()
        XCTAssertEqual(reopened.limit, 10)
        XCTAssertEqual(reopened.allEntries.count, 10)
    }

    func testUnreadableFileIsSetAside() throws {
        let file = directory.appendingPathComponent("transcription_history.json")
        let unreadable = Data("not a history".utf8)
        try unreadable.write(to: file)
        let service = makeService()
        XCTAssertEqual(try Data(contentsOf: file), unreadable)
        try service.addEntry(text: "First", provider: "macOS")
        try service.addEntry(text: "Second", provider: "macOS")
        XCTAssertEqual(makeService().allEntries.map(\.text), ["Second", "First"])
        let others = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != file.lastPathComponent }
        XCTAssertEqual(try others.map { try Data(contentsOf: $0) }, [unreadable])
    }

    func testDeletingTheHistoryDeletesUnreadableFiles() throws {
        let file = directory.appendingPathComponent("transcription_history.json")
        func files() throws -> [String] { try FileManager.default.contentsOfDirectory(atPath: directory.path) }

        try Data("not a history".utf8).write(to: file)
        var service = makeService()
        try service.addEntry(text: "Text", provider: "macOS")
        XCTAssertEqual(try files().count, 2)
        XCTAssertTrue(service.hasUnreadableFiles)
        try service.delete(service.allEntries)
        XCTAssertEqual(try files(), [file.lastPathComponent])
        XCTAssertFalse(service.hasUnreadableFiles)

        try Data("not a history".utf8).write(to: file)
        service = makeService()
        try service.setLimit(0)
        XCTAssertEqual(try files(), [])
    }

    func testDeletingTheHistoryLeavesAFolderInItsPlace() throws {
        let folder = directory.appendingPathComponent("transcription_history.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("other".utf8).write(to: folder.appendingPathComponent("other.txt"))
        let service = makeService()
        XCTAssertThrowsError(try service.delete([]))
        XCTAssertThrowsError(try service.addEntry(text: "Text", provider: "macOS"))
        try service.setLimit(0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("other.txt").path))
    }

    func testFileOutOfReachAtLaunchIsSetAsideLater() throws {
        try makeService().addEntry(text: "Earlier", provider: "macOS")
        let permissions = [FileAttributeKey.posixPermissions: 0o700]
        defer { try? FileManager.default.setAttributes(permissions, ofItemAtPath: directory.path) }
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: directory.path)
        let service = makeService()
        try FileManager.default.setAttributes(permissions, ofItemAtPath: directory.path)
        try service.addEntry(text: "Later", provider: "macOS")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path).count, 2)
    }

    func testRemovedUnreadableFileDoesNotStopSaving() throws {
        let file = directory.appendingPathComponent("transcription_history.json")
        try Data("not a history".utf8).write(to: file)
        let service = makeService()
        try FileManager.default.removeItem(at: file)
        try service.addEntry(text: "Text", provider: "macOS")
        XCTAssertEqual(makeService().allEntries.count, 1)
    }

    func testSavesNothingWhenTurnedOff() throws {
        let service = makeService()
        try service.addEntry(text: "Before", provider: "macOS")
        try service.setLimit(0)
        try service.addEntry(text: "After", provider: "macOS")
        XCTAssertTrue(service.allEntries.isEmpty)
        XCTAssertTrue(makeService().allEntries.isEmpty)
    }

    func testRaisingTheLimitKeepsEverything() throws {
        let service = makeService()
        try service.addEntry(text: "Text", provider: "macOS")
        try service.setLimit(100)
        XCTAssertEqual(service.allEntries.count, 1)
    }

    func testUnknownLimitFallsBackToTheDefault() throws {
        defaults.set(-3, forKey: "transcriptionHistoryLimit")
        XCTAssertEqual(makeService().limit, TranscriptionHistoryService.defaultLimit)
    }

    func testExistingHistoryIsNotShortenedByTheDefault() throws {
        let earlier = makeService()
        try earlier.setLimit(50)
        for number in 1...40 { try earlier.addEntry(text: "Text \(number)", provider: "macOS") }
        defaults.removeObject(forKey: "transcriptionHistoryLimit")

        let service = makeService()
        XCTAssertEqual(service.limit, 50)
        try service.addEntry(text: "New", provider: "macOS")
        XCTAssertEqual(service.allEntries.count, 41)
        XCTAssertEqual(makeService().limit, 50)
    }

    func testDeletingLeavesTranscriptionsSavedMeanwhile() throws {
        let service = makeService()
        try service.addEntry(text: "Old", provider: "macOS")
        let shown = service.allEntries
        try service.addEntry(text: "New", provider: "macOS")
        try service.delete(shown)
        XCTAssertEqual(service.allEntries.map(\.text), ["New"])
        XCTAssertEqual(makeService().allEntries.map(\.text), ["New"])
    }

    func testNothingChangesWhenTheFileCannotBeWritten() throws {
        let service = makeService()
        try service.addEntry(text: "Text", provider: "macOS")
        try FileManager.default.removeItem(at: directory)
        defer { try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true) }
        XCTAssertThrowsError(try service.setLimit(0))
        XCTAssertThrowsError(try service.addEntry(text: "New", provider: "macOS"))
        XCTAssertThrowsError(try service.delete(service.allEntries))
        XCTAssertEqual(service.limit, TranscriptionHistoryService.defaultLimit)
        XCTAssertEqual(service.allEntries.map(\.text), ["Text"])
    }

    func testFullHistoryOfTheStandardSizeKeepsItsRoom() throws {
        let earlier = makeService()
        for number in 1...25 { try earlier.addEntry(text: "Text \(number)", provider: "macOS") }
        XCTAssertEqual(makeService().limit, 25)
        defaults.removeObject(forKey: "transcriptionHistoryLimit")
        XCTAssertEqual(makeService().limit, 50)
    }
}
