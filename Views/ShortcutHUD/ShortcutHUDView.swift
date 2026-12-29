import SwiftUI

struct ShortcutHUDView: View {
    let hotKeyService: HotKeyService?
    let shortcutManager: ShortcutSettingsManager
    let globalActions: [String: () -> Void]

    var body: some View {
        VStack(spacing: 20) {
            Text("Keyboard Shortcuts")
                .font(.system(size: 19, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            // Two-column layout
            HStack(alignment: .top, spacing: 32) {
                // Left column: Global + STT Panel
                VStack(alignment: .leading, spacing: 16) {
                    ShortcutSection(title: NSLocalizedString("In Any App", comment: "Shortcut HUD section"), items: globalShortcuts)
                    ShortcutSection(title: NSLocalizedString("Transcription Panel", comment: "Shortcut HUD section"), items: sttPanelShortcuts)
                }

                // Right column: TTS Panel + Common
                VStack(alignment: .leading, spacing: 16) {
                    ShortcutSection(title: NSLocalizedString("Speech Panel", comment: "Shortcut HUD section"), items: ttsPanelShortcuts)
                    ShortcutSection(title: NSLocalizedString("Both Panels", comment: "Shortcut HUD section"), items: commonShortcuts)
                }
            }

            // Footer
            HStack(spacing: 7) {
                KeyCap(keys: "esc")
                Text("Close")
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 13).fill(Palette.window)
        )
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.line) }
    }

    // MARK: - Shortcut Data

    private var globalShortcuts: [ShortcutItem] {
        guard let service = hotKeyService else { return [] }
        return [
            ShortcutItem(name: NSLocalizedString("Transcription", comment: "Shortcut HUD action"), shortcut: service.sttKeyCombo.displayString, action: globalActions["toggleSTT"]),
            ShortcutItem(name: NSLocalizedString("Speak Selected Text", comment: "Shortcut HUD action"), shortcut: service.ttsKeyCombo.displayString, action: globalActions["toggleTTS"]),
            ShortcutItem(name: NSLocalizedString("Speak Text on Screen", comment: "Shortcut HUD action"), shortcut: service.ocrKeyCombo.displayString, action: globalActions["ocr"]),
            ShortcutItem(name: NSLocalizedString("Subtitles", comment: "Shortcut HUD action"), shortcut: service.subtitleKeyCombo.displayString, action: globalActions["subtitle"]),
            ShortcutItem(name: NSLocalizedString("Record with Floating Mic", comment: "Shortcut HUD action"), shortcut: service.quickTranscriptionKeyCombo.displayString, action: globalActions["quickTranscription"]),
            ShortcutItem(name: NSLocalizedString("Show Shortcuts", comment: "Shortcut HUD action"), shortcut: service.shortcutHUDKeyCombo.displayString),
        ]
    }

    private var sttPanelShortcuts: [ShortcutItem] {
        ShortcutAction.allCases
            .filter { $0.category == "STT Panel" }
            .filter { PermissionService.shared.accessibilityGranted || ($0 != .sttPaste && $0 != .sttTargetSelect) }
            .map { action in
                ShortcutItem(
                    name: action.displayName,
                    shortcut: shortcutManager.shortcut(for: action).displayString
                )
            }
    }

    private var ttsPanelShortcuts: [ShortcutItem] {
        ShortcutAction.allCases
            .filter { $0.category == "TTS Panel" }
            .map { action in
                ShortcutItem(
                    name: action.displayName,
                    shortcut: shortcutManager.shortcut(for: action).displayString
                )
            }
    }

    private var commonShortcuts: [ShortcutItem] {
        ShortcutAction.allCases
            .filter { $0.category == "Common" }
            .map { action in
                ShortcutItem(
                    name: action.displayName,
                    shortcut: shortcutManager.shortcut(for: action).displayString
                )
            }
    }
}

// MARK: - Supporting Views

struct ShortcutSection: View {
    let title: String
    let items: [ShortcutItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.bottom, 3)

            ForEach(items) { item in
                ShortcutRow(item: item)
            }
        }
    }
}

struct ShortcutRow: View {
    let item: ShortcutItem
    @State private var isHovered = false

    var body: some View {
        if let action = item.action {
            Button(action: action) { row }
                .buttonStyle(.plain)
                .onHover { isHovered = $0 }
                .help("Click to execute")
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 14) {
            Text(item.name)
                .font(.system(size: 13))
                .lineLimit(1)
                .frame(minWidth: 140, alignment: .leading)

            Spacer(minLength: 4)

            KeyCap(keys: item.shortcut)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(isHovered ? Palette.control : Color.clear)
        )
        .contentShape(Rectangle())
    }
}

struct ShortcutItem: Identifiable {
    let id = UUID()
    let name: String
    let shortcut: String
    var action: (() -> Void)? = nil
}
