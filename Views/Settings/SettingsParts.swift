import SwiftUI

/// A settings page: grouped sections that scroll.
struct SettingsPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .tint(Palette.accent)
    }
}

/// The explanation under a section.
struct SettingsNote: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .multilineTextAlignment(.leading)
    }
}

/// A row of two lines with its control centred beside them.
struct SettingsRow<Label: View, Control: View>: View {
    @ViewBuilder let label: Label
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            label
            Spacer(minLength: 8)
            control
        }
        .padding(.vertical, 3)
    }
}

/// A slider with its value beside it.
struct SettingsSlider: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let label: (Double) -> String

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 10) {
                Slider(value: $value, in: range, step: step) { Text(title) }
                    .labelsHidden()
                    .frame(width: 200)
                Text(verbatim: label(value))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 52, alignment: .trailing)
            }
        }
    }
}

/// Shown where a provider is chosen while some of them have no key yet.
/// A switch that only matters while the setting above it is on: indented under it, and dimmed while that is off.
struct DependentToggle: View {
    let title: LocalizedStringKey
    @Binding var isOn: Bool
    let isAvailable: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(title)
                .foregroundStyle(isAvailable ? .primary : .tertiary)
                .padding(.leading, 20)
        }
        .disabled(!isAvailable)
    }
}

struct MissingKeysNote: View {
    var body: some View {
        SettingsNote("Providers without an API key are not listed. Add keys under API Keys.")
    }
}
