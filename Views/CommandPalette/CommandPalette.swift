import AppKit
import Observation

/// What the command palette lists, what is selected, and what a key means.
@MainActor
@Observable
final class CommandPalette {
    enum Page { case commands, history, shortcuts }

    /// A command with the key that runs it.
    struct Item: Identifiable {
        let key: Character
        let command: AppCommand
        var id: AppCommand.ID { command.id }
    }

    enum Row: Hashable {
        case command(AppCommand.ID)
        case entry(UUID)
    }

    enum Input: Equatable { case up, down, confirm, cancel, character(Character) }

    enum Choice {
        case run(AppCommand.ID)
        case open(TranscriptionHistoryEntry)
        case close
    }

    private(set) var page = Page.commands
    /// The highlighted row. It stays with its command, so it goes away with it.
    private(set) var selection: Row?
    let entries: [TranscriptionHistoryEntry]
    private let state: AppState
    /// The commands behind the keys as the user last saw them, so that a key meant to
    /// stop something never starts it when it has just ended by itself.
    @ObservationIgnored private var seen: [Character: AppCommand.ID] = [:]

    init(state: AppState, entries: [TranscriptionHistoryEntry]? = nil) {
        self.state = state
        self.entries = entries ?? TranscriptionHistoryService.shared.allEntries
        remember()
        selectFirst()
    }

    // MARK: - Content

    /// The commands in the order shown: what can be stopped comes first.
    var sections: [[Item]] { Self.sections(for: state, hasHistory: !entries.isEmpty) }

    /// `app` is the app whose selection is spoken; the one in front unless given.
    static func sections(for state: AppState, hasHistory: Bool, app: NSRunningApplication? = nil) -> [[Item]] {
        let panel = Item(key: "R", command: .panelRecording(state)), mic = Item(key: "M", command: .floatingMicRecording(state))
        let transcription = (state.isQuickRecording ? [mic, panel] : [panel, mic])
            + [Item(key: "F", command: .audioFile(state)), Item(key: "H", command: .history(state, isEmpty: !hasHistory))]
        let speech = Item(key: "T", command: .speech(state, from: app)), screen = Item(key: "O", command: .speakScreen(state))
        let others = [Item(key: "S", command: .subtitles(state)), Item(key: ",", command: .settings())]
        guard state.isSpeechActive else { return [transcription, [speech, screen], others] }
        let pause = AppCommand.pause(state).map { [Item(key: "P", command: $0)] } ?? []
        return [[speech] + pause, transcription, [screen], others]
    }

    /// Runs a chosen command unless the app has moved on since.
    static func run(_ id: AppCommand.ID, in state: AppState, app: NSRunningApplication? = nil) -> Bool {
        guard let command = sections(for: state, hasHistory: true, app: app).joined().first(where: { $0.id == id })?.command, command.isEnabled else { return false }
        command.action()
        return true
    }

    // MARK: - Input

    func handle(_ input: Input) -> Choice? {
        switch input {
        case .up: move(by: -1)
        case .down: move(by: 1)
        case .confirm: return selection.flatMap(choose)
        case .cancel:
            if page == .commands { return .close }
            let origin = page
            page = .commands
            remember()
            selection = nil
            if origin == .history, rows.contains(.command(.history)) { selection = .command(.history) } else { selectFirst() }
        case .character(let character): 
            // Some letters, such as ß, become two
            let uppercase = character.uppercased()
            return choose(uppercase.count == 1 ? Character(uppercase) : character)
        }
        return nil
    }

    /// Chooses a row, as Return and a click do.
    func choose(_ row: Row) -> Choice? {
        guard rows.contains(row) else { return nil }
        selection = row
        switch row {
        case .command(.history):
            page = .history
            selectFirst()
            return nil
        case .command(let id): return .run(id)
        case .entry(let id): return entries.first { $0.id == id }.map(Choice.open)
        }
    }

    func showShortcuts() {
        page = .shortcuts
        selection = nil
    }

    private func choose(_ character: Character) -> Choice? {
        switch page {
        case .shortcuts: return nil
        case .history:
            guard let number = character.wholeNumberValue, entries.indices.contains(number - 1) else { return nil }
            return choose(.entry(entries[number - 1].id))
        case .commands:
            if character == "?" || character == "/" { showShortcuts(); return nil }
            guard let item = sections.joined().first(where: { $0.key == character }) else { return nil }
            guard seen[character] == item.id else { remember(); return nil }
            return choose(.command(item.id))
        }
    }

    /// The rows that can be chosen, from the top.
    private var rows: [Row] {
        switch page {
        case .commands: return sections.joined().filter(\.command.isEnabled).map { .command($0.id) }
        case .history: return entries.map { .entry($0.id) }
        case .shortcuts: return []
        }
    }

    private func move(by step: Int) {
        let rows = rows
        guard !rows.isEmpty else { return }
        guard let selection, let index = rows.firstIndex(of: selection) else {
            return self.selection = step > 0 ? rows.first : rows.last
        }
        self.selection = rows[(index + step + rows.count) % rows.count]
    }

    private func selectFirst() { selection = rows.first }

    private func remember() {
        seen = Dictionary(sections.joined().map { ($0.key, $0.id) }, uniquingKeysWith: { first, _ in first })
    }
}
