import SwiftUI

struct CommandPaletteView: View {
    let palette: CommandPalette
    let appState: AppState
    /// Runs what a click chose; keys go through the palette's window.
    let onChoice: (CommandPalette.Choice) -> Void

    private static let rowHeight: CGFloat = 36
    private static let maxVisibleEntries = 9

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            switch palette.page {
            case .commands: commands
            case .history: history
            case .shortcuts: ShortcutListView(hotKeyService: appState.hotKeyService, shortcutManager: .shared)
            }
            footer
        }
        .frame(width: palette.page == .shortcuts ? nil : 440)
        .background(Palette.window)
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.line) }
        .fixedSize()
        .onChange(of: palette.selection, initial: true) { _, selection in announce(selection) }
    }

    // MARK: - Parts

    @ViewBuilder
    private var header: some View {
        switch palette.page {
        case .commands:
            if let status {
                HStack(spacing: 8) {
                    Circle().fill(status.color).frame(width: 8, height: 8)
                    Text(status.text).font(.system(size: 13, weight: .medium))
                    Spacer()
                    if appState.isRecording {
                        Text(verbatim: TranscriptionFloatingView.duration(appState.recordingDuration))
                            .font(.system(size: 13).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .headerInsets()
                .accessibilityElement(children: .combine)
            } else {
                Color.clear.frame(height: 8)
            }
        case .history:
            Text("Transcription History").font(.system(size: 13, weight: .medium)).headerInsets()
        case .shortcuts:
            EmptyView()
        }
    }

    private var commands: some View {
        ForEach(Array(palette.sections.enumerated()), id: \.offset) { index, items in
            if index > 0 {
                Rectangle().fill(Palette.line).frame(height: 1).padding(.horizontal, 16).padding(.vertical, 6)
            }
            ForEach(items) { item in
                let command = item.command
                row(.command(item.id), key: String(item.key), symbol: command.symbol, tile: command.tile, title: command.title,
                    detail: detail(of: command))
                    .disabled(!command.isEnabled)
                    .opacity(command.isEnabled ? 1 : 0.75)
                    .help(!command.isEnabled && appState.isTranscriptionBusy ? Text("Available after the transcription ends") : Text(verbatim: ""))
            }
        }
        .padding(.horizontal, 8)
    }

    private var history: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(palette.entries.enumerated()), id: \.element.id) { index, entry in
                        row(.entry(entry.id), key: index < 9 ? String(index + 1) : "", symbol: "clock", tile: Palette.recording,
                            title: entry.preview, detail: "\(entry.formattedDay) \(entry.formattedTime)")
                            .id(CommandPalette.Row.entry(entry.id))
                    }
                }
                .padding(.horizontal, 8)
            }
            .frame(height: CGFloat(min(palette.entries.count, Self.maxVisibleEntries)) * Self.rowHeight)
            .onChange(of: palette.selection) { _, selection in
                if let selection { proxy.scrollTo(selection) }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 16) {
            switch palette.page {
            case .commands:
                hint("↑↓", "Select")
                hint("return", "Run")
                hint("esc", "Close")
                Spacer()
                Button { palette.showShortcuts() } label: { hint("?", "All Shortcuts") }.buttonStyle(.plain)
            case .history:
                hint("↑↓", "Select")
                hint("return", "Open")
                hint("esc", "Back")
                Spacer()
            case .shortcuts:
                hint("esc", "Back")
                Spacer()
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .background(Palette.control)
        .padding(.top, 8)
    }

    private func hint(_ keys: String, _ text: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            KeyCap(keys: keys)
            Text(text).lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ id: CommandPalette.Row, key: String, symbol: String, tile: Color, title: String, detail: String) -> some View {
        let isSelected = palette.selection == id
        return Button {
            if let choice = palette.choose(id) { onChoice(choice) }
        } label: {
            HStack(spacing: 11) {
                Text(verbatim: key)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.primary)
                    .frame(width: 24, height: 24)
                    .background(key.isEmpty ? Color.clear : Palette.card, in: RoundedRectangle(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(key.isEmpty ? 0 : 0.16)) }
                SymbolTile(symbol: symbol, color: tile)
                    .overlay { RoundedRectangle(cornerRadius: 5.5).strokeBorder(.white.opacity(isSelected ? 0.55 : 0)) }
                Text(verbatim: title)
                    .font(.system(size: 14))
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(verbatim: detail)
                    .font(.system(size: 12))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : .secondary)
                    .fixedSize()
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .frame(height: Self.rowHeight)
            .background(isSelected ? Palette.accent : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(title), \(key)"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Texts

    private var status: (text: LocalizedStringKey, color: Color)? {
        switch appState.transcriptionState {
        case .preparing where !appState.isHearing: return ("Starting...", Palette.recording)
        case .preparing, .recording: return ("Recording", Palette.recording)
        case .transcribingFile, .processing: return ("Transcribing...", Palette.recording)
        case .idle, .result, .error: break
        }
        switch appState.ttsState {
        case .loading: return ("Loading...", Palette.accent)
        case .speaking: return ("Speaking", Palette.accent)
        case .paused: return ("Paused", Palette.accent)
        case .idle, .error: return nil
        }
    }

    private func detail(of command: AppCommand) -> String {
        if command.id == .history { return "›" }
        if command.isOn { return NSLocalizedString("On", comment: "State of a command that is switched on") }
        return command.keys?.displayString ?? ""
    }

    /// The keyboard focus stays with the window, so VoiceOver is told what is selected.
    private func announce(_ selection: CommandPalette.Row?) {
        let title: String?
        switch selection {
        case .command(let id): title = palette.sections.joined().first { $0.id == id }?.command.title
        case .entry(let id): title = palette.entries.first { $0.id == id }?.preview
        case nil: title = nil
        }
        if let title { AccessibilityNotification.Announcement(title).post() }
    }
}

private extension View {
    func headerInsets() -> some View {
        padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 6)
    }
}
