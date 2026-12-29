import SwiftUI

struct GeneralSettingsView: View {
    @Environment(AppState.self) var appState

    var body: some View {
        @Bindable var appState = appState

        SettingsPage {
            Section {
                LaunchAtLoginToggle()
            }

            Section {
                Picker("Keep in Front of Other Apps", selection: $appState.panelStyle) {
                    ForEach(PanelStyle.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                SettingsSlider(title: "Text Size", value: $appState.panelTextFontSize,
                               range: AppState.minPanelTextFontSize...AppState.maxPanelTextFontSize, step: 1) { "\(Int($0)) pt" }
            } header: {
                Text("Transcription and Speech Panels")
            } footer: {
                SettingsNote("In use means during a transcription or speech, including paused speech.")
            }

            Section {
                PermissionRows()
            } header: {
                Text("Permissions")
            } footer: {
                PermissionNote()
            }
        }
        .onAppear { PermissionService.shared.startMonitoring(for: .settings) }
        .onDisappear { PermissionService.shared.stopMonitoring(for: .settings) }
    }
}

struct LaunchAtLoginToggle: View {
    @State private var isEnabled = LaunchAtLoginService.shared.isEnabled

    var body: some View {
        Toggle("Open at Login", isOn: $isEnabled)
            .onChange(of: isEnabled) { _, value in
                LaunchAtLoginService.shared.isEnabled = value
                // macOS can refuse; the switch then goes back.
                isEnabled = LaunchAtLoginService.shared.isEnabled
            }
    }
}
