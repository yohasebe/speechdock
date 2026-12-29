import Foundation
import Observation

/// A single transcription history entry
struct TranscriptionHistoryEntry: Codable, Identifiable {
    let id: UUID
    let date: Date
    let provider: String
    let text: String
    let wordCount: Int

    /// Short preview text for menu display (first 40 characters)
    var preview: String {
        let cleaned = text.replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.count <= 40 {
            return cleaned
        }
        return String(cleaned.prefix(40)) + "..."
    }

    /// Shared formatter for `formattedDate` (DateFormatter creation is expensive)
    private static let sharedDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()

    /// The day, as "Today" or "Yesterday" when it is.
    var formattedDay: String { Self.dayFormatter.string(from: date) }

    var formattedTime: String { Self.timeFormatter.string(from: date) }

    /// Formatted date string for display
    var formattedDate: String {
        Self.sharedDateFormatter.string(from: date)
    }
}

/// Manages transcription history persistence using JSON file in Application Support
@MainActor
@Observable
final class TranscriptionHistoryService {
    static let shared = TranscriptionHistoryService()

    /// The numbers of transcriptions that can be kept; 0 keeps none.
    static let limits = [0, 10, 25, 50, 100]
    static let defaultLimit = 25
    private static let limitKey = "transcriptionHistoryLimit"

    /// How many transcriptions are kept.
    private(set) var limit: Int

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let directory: URL?
    private let fileName = "transcription_history.json"
    private var entries: [TranscriptionHistoryEntry] = []
    /// Whether the file could not be read; it is set aside before the next one is written.
    @ObservationIgnored private var isFileUnreadable = false

    /// - Parameter directory: Where the file is kept; the app's own folder when nil.
    init(defaults: UserDefaults = .standard, directory: URL? = nil) {
        self.defaults = defaults
        self.directory = directory
        let saved = defaults.object(forKey: Self.limitKey) as? Int
        limit = Self.defaultLimit
        loadHistory()
        if let saved, Self.limits.contains(saved) {
            limit = saved
        } else {
            // A history from before the number could be chosen held up to 50; a full one keeps that.
            if entries.count >= Self.defaultLimit { limit = Self.limits.first { $0 >= max(50, entries.count) } ?? entries.count }
            defaults.set(limit, forKey: Self.limitKey)
        }
    }

    /// Changes how many are kept. Lowering it deletes the oldest ones; when the file
    /// cannot be written, nothing changes.
    func setLimit(_ newLimit: Int) throws {
        if newLimit == 0 { try deleteUnreadableFiles() }
        if entries.count > newLimit { try replaceEntries(with: Array(entries.prefix(newLimit))) }
        limit = newLimit
        defaults.set(newLimit, forKey: Self.limitKey)
    }

    /// Deletes the given transcriptions, and the files that could not be read, which may hold
    /// more; when the file cannot be written, the transcriptions stay.
    func delete(_ deleted: [TranscriptionHistoryEntry]) throws {
        try deleteUnreadableFiles()
        let ids = Set(deleted.map(\.id))
        try replaceEntries(with: entries.filter { !ids.contains($0.id) })
    }

    /// Get all history entries (newest first)
    var allEntries: [TranscriptionHistoryEntry] {
        entries
    }

    /// Adds a transcription; when the file cannot be written, nothing changes.
    func addEntry(text: String, provider: String) throws {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard limit > 0, !trimmed.isEmpty else { return }

        let entry = TranscriptionHistoryEntry(
            id: UUID(),
            date: Date(),
            provider: provider,
            text: trimmed,
            wordCount: TextStatistics.wordCount(trimmed)
        )

        try replaceEntries(with: Array(([entry] + entries).prefix(limit)))
    }

    // MARK: - Persistence

    private var historyFileURL: URL? {
        if let directory { return directory.appendingPathComponent(fileName) }
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let appDir = appSupport.appendingPathComponent("SpeechDock", isDirectory: true)

        // Ensure directory exists
        try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

        return appDir.appendingPathComponent(fileName)
    }

    private func loadHistory() {
        guard let url = historyFileURL else { return }

        do {
            let data = try Data(contentsOf: url)
            entries = try JSONDecoder().decode([TranscriptionHistoryEntry].self, from: data)
            dprint("TranscriptionHistoryService: Loaded \(entries.count) entries")

        } catch CocoaError.fileReadNoSuchFile {
            // Nothing has been saved yet
        } catch {
            dprint("TranscriptionHistoryService: Failed to load history: \(error)")
            isFileUnreadable = true
        }
    }

    private static let unreadablePrefix = "transcription_history_unreadable_"

    /// Whether deleting the history also deletes files that could not be read.
    var hasUnreadableFiles: Bool { isFileUnreadable || (try? setAsideFiles().isEmpty) == false }

    private func setAsideFiles() throws -> [URL] {
        guard let directory = historyFileURL?.deletingLastPathComponent() else { return [] }
        return try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isRegularFileKey]).filter {
            $0.lastPathComponent.hasPrefix(Self.unreadablePrefix) && $0.pathExtension == "json"
                && Self.isRegularFile($0)
        }
    }

    private static func isRegularFile(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    }

    private func deleteUnreadableFiles() throws {
        guard let url = historyFileURL else { return }
        let manager = FileManager.default
        if isFileUnreadable, Self.isRegularFile(url) || !manager.fileExists(atPath: url.path) {
            do { try manager.removeItem(at: url) } catch CocoaError.fileNoSuchFile {}
            isFileUnreadable = false
        }
        for file in try setAsideFiles() { try manager.removeItem(at: file) }
    }

    private func replaceEntries(with newEntries: [TranscriptionHistoryEntry]) throws {
        try save(newEntries)
        entries = newEntries
    }

    private func save(_ entries: [TranscriptionHistoryEntry]) throws {
        guard let url = historyFileURL else { throw CocoaError(.fileNoSuchFile) }
        if isFileUnreadable {
            let kept = url.deletingLastPathComponent().appendingPathComponent("\(Self.unreadablePrefix)\(UUID().uuidString).json")
            do {
                try FileManager.default.moveItem(at: url, to: kept)
            } catch CocoaError.fileNoSuchFile {
                // It has been removed meanwhile
            }
            isFileUnreadable = false
        }
        try JSONEncoder().encode(entries).write(to: url, options: .atomic)
    }
}
