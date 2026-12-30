import SwiftUI

struct SubtitleSettingsView: View {
    @Environment(AppState.self) var appState

    var body: some View {
        @Bindable var appState = appState

        SettingsPage {
            Section {
                Toggle("Show subtitles while recording", isOn: $appState.subtitleModeEnabled)
                DependentToggle(title: "Hide the transcription panel meanwhile", isOn: $appState.subtitleHidePanelWhenActive,
                                isAvailable: appState.subtitleModeEnabled)
            }

            Section("Appearance") {
                Picker("Position", selection: $appState.subtitlePosition) {
                    ForEach(SubtitlePosition.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Lines", selection: $appState.subtitleMaxLines) {
                    ForEach(2...8, id: \.self) { Text(verbatim: "\($0)").tag($0) }
                }
                SettingsSlider(title: "Text Size", value: $appState.subtitleFontSize, range: 18...48, step: 2) { "\(Int($0)) pt" }
                SettingsSlider(title: "Text Opacity", value: $appState.subtitleOpacity, range: 0.3...1.0, step: 0.05, label: Self.percent)
                SettingsSlider(title: "Background Opacity", value: $appState.subtitleBackgroundOpacity, range: 0.1...0.9, step: 0.05, label: Self.percent)
                HStack {
                    Spacer()
                    Button("Restore Defaults") {
                        appState.subtitlePosition = .bottom
                        appState.subtitleFontSize = 28.0
                        appState.subtitleOpacity = 0.85
                        appState.subtitleBackgroundOpacity = 0.5
                        appState.subtitleMaxLines = 3
                    }
                }
            }
        }
    }

    private static func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)))
    }
}
