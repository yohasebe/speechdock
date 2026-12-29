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
                Picker("Window Style", selection: $appState.panelStyle) {
                    ForEach(PanelStyle.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                SettingsSlider(title: "Text Size", value: $appState.panelTextFontSize,
                               range: AppState.minPanelTextFontSize...AppState.maxPanelTextFontSize, step: 1) { "\(Int($0)) pt" }
            } header: {
                Text("Transcription and Speech Panels")
            } footer: {
                SettingsNote("A floating panel stays in front of other apps. A new style applies the next time a panel opens.")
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
