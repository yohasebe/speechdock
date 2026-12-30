import SwiftUI

struct TranslationSettingsView: View {
    @Environment(AppState.self) var appState
    @State private var availableLanguages: [LanguageCode] = []
    @State private var isLoadingLanguages = true

    var body: some View {
        @Bindable var appState = appState

        SettingsPage {
            Section {
                Picker("Provider", selection: $appState.translationProvider) {
                    ForEach(availableProviders) { Text($0.displayName).tag($0) }
                }
                if appState.translationProvider != .macOS {
                    Picker("Model", selection: $appState.selectedTranslationModel) {
                        ForEach(appState.translationProvider.availableModels) { Text($0.name).tag($0.id) }
                    }
                }
                if isLoadingLanguages {
                    LabeledContent("Translate to") { ProgressView().controlSize(.small) }
                } else {
                    Picker("Translate to", selection: $appState.translationTargetLanguage) {
                        ForEach(availableLanguages) { Text($0.displayName).tag($0) }
                    }
                }
            } footer: {
                if appState.translationProvider == .macOS {
                    SettingsNote("Languages appear here once downloaded in System Settings > General > Language & Region > Translation Languages.")
                } else {
                    SettingsNote("Subtitles use the provider's default model instead of the one chosen here.")
                }
            }

            Section {
                Toggle("Translate subtitles", isOn: $appState.subtitleTranslationEnabled)
                    .disabled(!appState.subtitleTranslationEnabled && (appState.isSTTLanguageSameAsTranslationTarget || availableProviders.isEmpty))
                DependentToggle(title: "Show the original above the translation", isOn: $appState.subtitleShowOriginal,
                                isAvailable: appState.subtitleTranslationEnabled)
            } header: {
                Text("Subtitles")
            } footer: {
                if availableProviders.isEmpty {
                    MissingKeysNote()
                } else if appState.isSTTLanguageSameAsTranslationTarget {
                    SettingsNote("The spoken language is already the target language")
                }
            }
        }
        .task(id: appState.translationProvider) { await loadAvailableLanguages() }
    }

    private var availableProviders: [TranslationProvider] {
        TranslationProvider.allCases.filter(TranslationFactory.canUse)
    }

    private func loadAvailableLanguages() async {
        isLoadingLanguages = true
        availableLanguages = await appState.translationProvider.availableTranslationLanguages()

        if !availableLanguages.contains(appState.translationTargetLanguage),
           let first = availableLanguages.first {
            appState.translationTargetLanguage = first
        }

        isLoadingLanguages = false
    }
}
