import SwiftUI

/// Every shortcut of the app and its panels, for looking up.
struct ShortcutListView: View {
    let hotKeyService: HotKeyService?
    let shortcutManager: ShortcutSettingsManager

    var body: some View {
        VStack(spacing: 20) {
            Text("Keyboard Shortcuts")
                .font(.system(size: 19, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            // Two-column layout
            HStack(alignment: .top, spacing: 32) {
                // Left column: Global + STT Panel
                VStack(alignment: .leading, spacing: 16) {
                    ShortcutSection(title: NSLocalizedString("In Any App", comment: "Shortcut list section"), items: globalShortcuts)
                    ShortcutSection(title: NSLocalizedString("Transcription Panel", comment: "Shortcut list section"), items: sttPanelShortcuts)
                }

                // Right column: TTS Panel + Common
                VStack(alignment: .leading, spacing: 16) {
                    ShortcutSection(title: NSLocalizedString("Speech Panel", comment: "Shortcut list section"), items: ttsPanelShortcuts)
                    ShortcutSection(title: NSLocalizedString("Both Panels", comment: "Shortcut list section"), items: commonShortcuts)
                }
            }
        }
        .padding(24)
    }

    // MARK: - Shortcut Data

    private var globalShortcuts: [ShortcutItem] {
        guard let service = hotKeyService else { return [] }
        return [
            ShortcutItem(name: NSLocalizedString("Transcription", comment: "Shortcut list action"), shortcut: service.sttKeyCombo.displayString),
            ShortcutItem(name: NSLocalizedString("Speak Selected Text", comment: "Shortcut list action"), shortcut: service.ttsKeyCombo.displayString),
            ShortcutItem(name: NSLocalizedString("Speak Text on Screen", comment: "Shortcut list action"), shortcut: service.ocrKeyCombo.displayString),
            ShortcutItem(name: NSLocalizedString("Subtitles", comment: "Shortcut list action"), shortcut: service.subtitleKeyCombo.displayString),
            ShortcutItem(name: NSLocalizedString("Record with Floating Mic", comment: "Shortcut list action"), shortcut: service.quickTranscriptionKeyCombo.displayString),
            ShortcutItem(name: NSLocalizedString("Command Palette", comment: "Shortcut list action"), shortcut: service.commandPaletteKeyCombo.displayString),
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

    var body: some View {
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
    }
}

struct ShortcutItem: Identifiable {
    let id = UUID()
    let name: String
    let shortcut: String
}
