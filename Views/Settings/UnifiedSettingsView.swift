import SwiftUI

struct UnifiedSettingsView: View {
    @Environment(AppState.self) var appState
    @Bindable var navigation: SettingsNavigation

    var body: some View {
        NavigationSplitView {
            List(selection: $navigation.selectedCategory) {
                ForEach(SettingsCategory.allCases) { category in
                    Label { Text(category.displayName) } icon: { SymbolTile(symbol: category.icon, color: category.color) }
                        .padding(.vertical, 3)
                    .tag(category)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 220)
        } detail: {
            detailView(for: navigation.selectedCategory ?? .general)
                .navigationTitle((navigation.selectedCategory ?? .general).displayName)
        }
    }

    @ViewBuilder
    private func detailView(for category: SettingsCategory) -> some View {
        switch category {
        case .general:
            GeneralSettingsView()
        case .speechToText:
            STTSettingsView()
        case .textToSpeech:
            TTSSettingsView()
        case .translation:
            TranslationSettingsView()
        case .subtitle:
            SubtitleSettingsView()
        case .shortcuts:
            ShortcutSettingsView()
        case .textReplacement:
            TextReplacementSettingsView()
        case .apiKeys:
            APISettingsView()
        case .about:
            AboutSettingsView()
        }
    }
}
