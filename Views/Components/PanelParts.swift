import SwiftUI

/// What a speech panel is doing, or what went wrong: always the row above the text.
struct PanelNotice: View {
    enum Kind { case progress, ready, error }

    let kind: Kind
    let text: String
    var onClose: (() -> Void)?
    var onCancel: (() -> Void)?

    var body: some View {
        PanelNoticeRow {
            switch kind {
            case .progress: ProgressView().controlSize(.small)
            case .ready: Image(systemName: "mic.fill").foregroundStyle(Palette.recording)
            case .error: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.recording)
            }
            Text(text)
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if let onCancel {
                Button("Cancel", action: onCancel).keyboardShortcut(.escape, modifiers: [])
            }
            if let onClose {
                Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 12, weight: .medium)) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Close")
                    .accessibilityLabel("Close")
            }
        }
    }
}

/// The frame of a notice. It lies over the text, so nothing moves when it comes and goes.
struct PanelNoticeRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        HStack(spacing: 8) { content }
            .font(.callout)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Palette.window, in: shape)
            .overlay { shape.strokeBorder(Palette.line) }
            .shadow(color: .black.opacity(0.1), radius: 3, y: 1)
            .accessibilityElement(children: .contain)
    }
}

/// What an empty panel says: what it does, and the ways to start.
struct PanelPrompt: View {
    let title: LocalizedStringKey
    var symbol: String?
    var keys: String?
    var action: LocalizedStringKey = ""
    var note: LocalizedStringKey?

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 9) {
                if let symbol { Image(systemName: symbol).foregroundStyle(Palette.recording) }
                Text(title)
            }
            .font(.system(size: 19, weight: .semibold))
            if let keys {
                HStack(spacing: 7) {
                    KeyCap(keys: keys)
                    Text(action)
                }
                .foregroundStyle(.secondary)
            }
            if let note { Text(note).foregroundStyle(.secondary) }
        }
        .font(.system(size: 13))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 24)
        .allowsHitTesting(false)
    }
}

/// The text of a speech panel on its sheet, with a prompt while it is empty.
struct PanelTextArea<Notice: View, Editor: View>: View {
    let text: String
    let prompt: PanelPrompt?
    @ViewBuilder let notice: Notice
    @ViewBuilder let editor: Editor

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        editor
            .frame(maxWidth: .infinity, minHeight: 90, maxHeight: .infinity)
            .overlay { if let prompt { prompt } }
            .overlay(alignment: .bottomTrailing) {
                if !text.isEmpty {
                    TextCountView(text: text)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Palette.card.opacity(0.9), in: Capsule())
                        .padding(7)
                        .allowsHitTesting(false)
                }
            }
            // Beside the count, which keeps the bottom right corner
            .overlay(alignment: .bottomLeading) { notice.padding(8).padding(.trailing, 110) }
            .background(Palette.card)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Palette.line).allowsHitTesting(false) }
            .padding(.horizontal, 10)
    }
}

/// The row under the text. The main control stays in the middle; the sides
/// show symbols only when their titles do not fit.
struct PanelFooter<Leading: View, Main: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let main: Main
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            side { leading }.frame(maxWidth: .infinity, alignment: .leading)
            main
            side { trailing }.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(height: 68)
    }

    private func side(@ViewBuilder _ content: () -> some View) -> some View {
        let content = content()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { content }.labelStyle(.titleAndIcon)
            HStack(spacing: 8) { content }.labelStyle(.iconOnly)
        }
    }
}

/// A setting in the panel's toolbar: its value, and a menu to change it.
struct PanelValueMenu<Content: View>: View {
    let name: String
    let symbol: String
    let value: String
    @ViewBuilder let content: Content

    var body: some View {
        Menu { content } label: { Label(value, systemImage: symbol).labelStyle(.titleAndIcon).lineLimit(1) }
            .help(name)
            .accessibilityLabel(name)
            .accessibilityValue(value)
    }
}

/// The choices of a setting as menu items, the current one checked.
struct PanelChoices<Value: Hashable>: View {
    let name: String
    @Binding var selection: Value
    let choices: [(value: Value, title: String)]

    var body: some View {
        Picker(name, selection: $selection) {
            ForEach(choices, id: \.value) { Text($0.title).tag($0.value) }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }
}

/// Text size, spelling and clearing, the same in both panels' "more" menu.
struct PanelTextMenuItems: View {
    let appState: AppState
    let hasText: Bool
    let canEdit: Bool
    let onClear: () -> Void

    var body: some View {
        Menu("Text Size") {
            Button("Larger") { appState.increasePanelTextFontSize() }
            Button("Smaller") { appState.decreasePanelTextFontSize() }
            Divider()
            Button("Default Size") { appState.resetPanelTextFontSize() }
        }
        Button("Check Spelling") { PanelTextViewHolder.shared.triggerSpellCheck() }
            .disabled(!hasText || !canEdit)
        Button("Clear Text", action: onClear)
            .disabled(!hasText || !canEdit)
    }
}

/// Shortcuts that have no visible button of their own.
struct PanelHiddenShortcuts: View {
    let appState: AppState
    @ObservedObject private var shortcuts = ShortcutSettingsManager.shared

    var body: some View {
        Group {
            Button("") { appState.increasePanelTextFontSize() }
                .applyCustomShortcut(shortcuts.shortcut(for: .fontSizeIncrease))
            Button("") { appState.increasePanelTextFontSize() }
                .keyboardShortcut("+", modifiers: .command)  // Also support ⌘+ (shift+=)
            Button("") { appState.decreasePanelTextFontSize() }
                .applyCustomShortcut(shortcuts.shortcut(for: .fontSizeDecrease))
            Button("") { appState.resetPanelTextFontSize() }
                .applyCustomShortcut(shortcuts.shortcut(for: .fontSizeReset))
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Apply a custom keyboard shortcut to a view
    @ViewBuilder
    func applyCustomShortcut(_ shortcut: CustomShortcut) -> some View {
        if let keyEquiv = shortcut.keyEquivalent {
            self.keyboardShortcut(keyEquiv, modifiers: shortcut.eventModifiers)
        } else {
            self
        }
    }
}

extension APIKeyManager {
    /// Whether a service can be chosen: it needs no key, or its key is set.
    func canUse(keyName: String?) -> Bool {
        keyName.map(hasAPIKey(for:)) ?? true
    }
}
