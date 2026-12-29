import SwiftUI

struct STTSettingsView: View {
    @Environment(AppState.self) var appState

    var body: some View {
        @Bindable var appState = appState

        SettingsPage {
            Section {
                Picker("Provider", selection: $appState.selectedRealtimeProvider) {
                    ForEach(providers) { Text($0.rawValue).tag($0) }
                }
                STTModelPicker(appState: appState)
                STTLanguagePicker(appState: appState)
                LabeledContent("Audio Input") { AudioInputMenu(appState: appState) }
            } footer: {
                if providers.count < RealtimeSTTProvider.allCases.count { MissingKeysNote() }
            }

            if [.gemini, .openAI].contains(appState.selectedRealtimeProvider) {
                Section {
                    SettingsSlider(title: "Stop After Silence Of", value: $appState.vadSilenceDuration, range: 1...10, step: 1, label: Self.seconds)
                    SettingsSlider(title: "Record for at Least", value: $appState.vadMinimumRecordingTime, range: 5...60, step: 5, label: Self.seconds)
                } header: {
                    Text("Automatic Stop")
                }
            }

            Section("Panel") {
                Toggle("Start recording when the panel opens", isOn: $appState.sttAutoStart)
                Toggle("Close the panel after pasting", isOn: $appState.closePanelAfterPaste)
            }

            Section {
                Picker("Transcriptions to Keep", selection: historyLimit) {
                    ForEach(TranscriptionHistoryService.limits, id: \.self) { limit in
                        Text(limit == 0 ? NSLocalizedString("Do Not Save", comment: "History setting")
                                        : String(format: NSLocalizedString("Last %d", comment: "History setting"), limit)).tag(limit)
                    }
                }
            } header: {
                Text("History")
            } footer: {
                SettingsNote("Saved on this Mac. Open them from Transcription History in the menu bar menu.")
            }
        }
    }

    private var historyLimit: Binding<Int> {
        let history = TranscriptionHistoryService.shared
        return Binding(get: { history.limit }, set: { limit in
            // Asked again if a transcription was saved while the question was open.
            var confirmed: Set<UUID> = []
            var asksAboutUnreadable = limit == 0 && history.hasUnreadableFiles
            while true {
                let deleted = Set(history.allEntries.dropFirst(limit).map(\.id))
                if deleted.isSubset(of: confirmed), !asksAboutUnreadable { break }
                guard HistoryAlert.confirmDeletion(count: deleted.count, includesUnreadable: limit == 0 && history.hasUnreadableFiles) else { return }
                asksAboutUnreadable = false
                confirmed = deleted
            }
            HistoryAlert.reportingDeletionFailure { try history.setLimit(limit) }
        })
    }

    private static func seconds(_ value: Double) -> String {
        Duration.seconds(value).formatted(.units(allowed: [.seconds], width: .narrow))
    }

    private var providers: [RealtimeSTTProvider] {
        RealtimeSTTProvider.allCases.filter { appState.apiKeyManager.canUse(keyName: $0.envKeyName) }
    }
}

/// Model picker for STT provider
struct STTModelPicker: View {
    @Bindable var appState: AppState
    @State private var availableModels: [RealtimeSTTModelInfo] = []

    var body: some View {
        Picker("Model", selection: $appState.selectedRealtimeSTTModel) {
            ForEach(availableModels) { model in
                Text(model.name).tag(model.id)
            }
        }
        .onAppear {
            loadModels()
        }
        .onChange(of: appState.selectedRealtimeProvider) { _, _ in
            loadModels()
        }
    }

    private func loadModels() {
        let service = RealtimeSTTFactory.makeService(for: appState.selectedRealtimeProvider)
        availableModels = service.availableModels()

        if !availableModels.contains(where: { $0.id == appState.selectedRealtimeSTTModel }) {
            if let defaultModel = availableModels.first(where: { $0.isDefault }) {
                appState.selectedRealtimeSTTModel = defaultModel.id
            } else if let firstModel = availableModels.first {
                appState.selectedRealtimeSTTModel = firstModel.id
            }
        }
    }


}

/// Language picker for STT provider
struct STTLanguagePicker: View {
    @Bindable var appState: AppState

    private var supportedLanguages: [LanguageCode] {
        LanguageCode.choices(for: appState.selectedRealtimeProvider)
    }

    var body: some View {
        Group {
            Picker("Language", selection: $appState.selectedSTTLanguage) {
                ForEach(supportedLanguages) { lang in
                    Text(lang.displayName).tag(lang.rawValue)
                }
            }
            .onAppear {
                ensureValidLanguageSelection()
            }
            .onChange(of: appState.selectedRealtimeProvider) { _, newProvider in
                let supported = LanguageCode.choices(for: newProvider)
                if let currentLang = LanguageCode(rawValue: appState.selectedSTTLanguage),
                   !supported.contains(currentLang) {
                    appState.selectedSTTLanguage = LanguageCode.defaultLanguage(for: newProvider).rawValue
                }
            }

        }
    }

    private func ensureValidLanguageSelection() {
        let supported = supportedLanguages

        if let currentLang = LanguageCode(rawValue: appState.selectedSTTLanguage) {
            if supported.contains(currentLang) {
                return
            }
        }

        appState.selectedSTTLanguage = LanguageCode.defaultLanguage(for: appState.selectedRealtimeProvider).rawValue
    }
}
