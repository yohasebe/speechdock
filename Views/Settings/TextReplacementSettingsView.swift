import SwiftUI

struct TextReplacementSettingsView: View {
    @StateObject private var service = TextReplacementService.shared

    var body: some View {
        SettingsPage {
            Section {
                ForEach(BuiltInPattern.allCases, id: \.self) { BuiltInPatternRowView(pattern: $0, service: service) }
            } footer: {
                SettingsNote("Replaced when text is read aloud, copied or pasted.")
            }

            Section("Your Replacements") {
                ForEach(service.rules) { rule in
                    RuleRowView(rule: rule, onUpdate: service.updateRule) {
                        if let index = service.rules.firstIndex(where: { $0.id == rule.id }) { service.removeRule(at: index) }
                    }
                }
                HStack {
                    Button("Add") { service.addRule() }
                    Spacer()
                    Button("Import...") { service.importRules(merge: true) }
                    Button("Export...") { service.exportRules() }
                        .disabled(service.rules.isEmpty)
                }
            }
        }
    }
}

// MARK: - Rule Row View

struct RuleRowView: View {
    let rule: TextReplacementRule
    let onUpdate: (TextReplacementRule) -> Void
    let onDelete: () -> Void

    @State private var findText: String
    @State private var replaceText: String
    @State private var isEnabled: Bool

    init(rule: TextReplacementRule, onUpdate: @escaping (TextReplacementRule) -> Void, onDelete: @escaping () -> Void) {
        self.rule = rule
        self.onUpdate = onUpdate
        self.onDelete = onDelete
        self._findText = State(initialValue: rule.find)
        self._replaceText = State(initialValue: rule.replace)
        self._isEnabled = State(initialValue: rule.isEnabled)
    }

    var body: some View {
        HStack(spacing: 8) {
            // Enable toggle
            Toggle(findText, isOn: $isEnabled)
                .labelsHidden()
                .onChange(of: isEnabled) { _, newValue in
                    var updated = rule
                    updated.isEnabled = newValue
                    onUpdate(updated)
                }

            // Find text field
            TextField("Find", text: $findText, prompt: Text("Find"))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .onChange(of: findText) { _, newValue in
                    var updated = rule
                    updated.find = newValue
                    onUpdate(updated)
                }

            // Replace text field
            TextField("Replace With", text: $replaceText, prompt: Text("Replace With"))
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .onChange(of: replaceText) { _, newValue in
                    var updated = rule
                    updated.replace = newValue
                    onUpdate(updated)
                }

            // Delete button
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Delete rule")
            .accessibilityLabel("\(NSLocalizedString("Delete rule", comment: "Text replacement")): \(findText)")
        }
    }
}

// MARK: - Built-in Pattern Row View

struct BuiltInPatternRowView: View {
    let pattern: BuiltInPattern
    @ObservedObject var service: TextReplacementService

    @State private var isEnabled: Bool
    @State private var replacement: String

    init(pattern: BuiltInPattern, service: TextReplacementService) {
        self.pattern = pattern
        self.service = service
        self._isEnabled = State(initialValue: service.isBuiltInPatternEnabled(pattern))
        self._replacement = State(initialValue: service.builtInPatternReplacement(pattern))
    }

    var body: some View {
        HStack(spacing: 8) {
            // Enable toggle
            Toggle(pattern.displayName, isOn: $isEnabled)
                .labelsHidden()
                .onChange(of: isEnabled) { _, newValue in
                    service.setBuiltInPatternEnabled(pattern, enabled: newValue)
                }

            // Pattern name
            Text(pattern.displayName)
                .frame(width: 120, alignment: .leading)

            // Arrow indicator
            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
                .font(.callout)

            // Replacement text field
            TextField("Replacement", text: $replacement)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .onChange(of: replacement) { _, newValue in
                    service.setBuiltInPatternReplacement(pattern, replacement: newValue)
                }

            // Reset button
            Button(action: {
                replacement = pattern.defaultReplacement
                service.setBuiltInPatternReplacement(pattern, replacement: pattern.defaultReplacement)
            }) {
                Image(systemName: "arrow.counterclockwise")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Reset to default")
            .accessibilityLabel("\(NSLocalizedString("Reset to default", comment: "Text replacement")): \(pattern.displayName)")
        }
    }
}
