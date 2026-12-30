import SwiftUI

struct TTSSettingsView: View {
    @Environment(AppState.self) var appState

    var body: some View {
        @Bindable var appState = appState

        SettingsPage {
            Section {
                Picker("Provider", selection: $appState.selectedTTSProvider) {
                    ForEach(providers) { Text($0.rawValue).tag($0) }
                }
                TTSModelPicker(appState: appState)
                TTSVoicePicker(appState: appState)
                if appState.selectedTTSProvider == .elevenLabs || appState.selectedTTSProvider == .grok {
                    Picker("Language", selection: $appState.selectedTTSLanguage) {
                        ForEach(LanguageCode.allCases) { Text($0.displayName).tag($0.rawValue) }
                    }
                }
                AudioOutputDevicePicker(appState: appState)
            } footer: {
                if providers.count < TTSProvider.allCases.count { MissingKeysNote() }
            }

            Section {
                SettingsSlider(title: "Speed", value: $appState.selectedTTSSpeed, range: 0.5...2.0, step: 0.05) {
                    TTSSpeedMenu.title($0)
                }
            } footer: {
                switch appState.selectedTTSProvider {
                case .openAI, .gemini, .grok: SettingsNote("Saved audio keeps its original speed.")
                case .elevenLabs: SettingsNote("ElevenLabs speaks at 0.7× to 1.2×.")
                case .macOS: EmptyView()
                }
            }

            Section("Panel") {
                Toggle("Start speaking when the panel opens with text", isOn: $appState.ttsAutoSpeak)
            }
        }
    }

    private var providers: [TTSProvider] {
        TTSProvider.allCases.filter { appState.apiKeyManager.canUse(keyName: $0.envKeyName) }
    }
}

/// Model picker for TTS provider
struct TTSModelPicker: View {
    @Bindable var appState: AppState
    @State private var availableModels: [TTSModelInfo] = []

    var body: some View {
        Picker("Model", selection: $appState.selectedTTSModel) {
            ForEach(availableModels) { model in
                Text(model.name).tag(model.id)
            }
        }
        .onAppear {
            loadModels()
        }
        .onChange(of: appState.selectedTTSProvider) { _, _ in
            loadModels()
        }
    }

    private func loadModels() {
        let service = TTSFactory.makeService(for: appState.selectedTTSProvider)
        availableModels = service.availableModels()

        if !availableModels.contains(where: { $0.id == appState.selectedTTSModel }) {
            if let defaultModel = availableModels.first(where: { $0.isDefault }) {
                appState.selectedTTSModel = defaultModel.id
            } else if let firstModel = availableModels.first {
                appState.selectedTTSModel = firstModel.id
            }
        }
    }


}

/// Voice picker for TTS provider
struct TTSVoicePicker: View {
    @Bindable var appState: AppState
    @State private var availableVoices: [TTSVoice] = []
    @State private var isRefreshing = false
    @State private var refreshFailed = false

    var body: some View {
        HStack {
            Picker("Voice", selection: $appState.selectedTTSVoice) {
                if appState.selectedTTSProvider == .macOS {
                    ForEach(voicesWithSections, id: \.id) { item in
                        if item.isSection {
                            Divider()
                            Text(item.sectionTitle)
                                .font(.callout)
                                .foregroundColor(.secondary)
                        } else if let voice = item.voice {
                            Text(voiceDisplayName(voice))
                                .tag(voice.id)
                        }
                    }
                } else {
                    ForEach(availableVoices) { voice in
                        Text(voiceDisplayName(voice))
                            .tag(voice.id)
                    }
                }
            }

            if appState.selectedTTSProvider == .elevenLabs {
                Button(action: refreshVoices) {
                    if isRefreshing {
                        ProgressView()
                            .scaleEffect(0.6)
                            .frame(width: 16, height: 16)
                    } else if refreshFailed {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.recording)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.borderless)
                .disabled(isRefreshing)
                .help(refreshFailed ? "The voices could not be fetched. Click to try again." : "Refresh voice list from API")
            }
        }
        .onAppear {
            loadVoices()
            refreshVoicesInBackgroundIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: TTSVoiceCache.didUpdateNotification)) { notification in
            if notification.object as? TTSProvider == appState.selectedTTSProvider { loadVoices() }
        }
        .onChange(of: appState.selectedTTSProvider) { _, _ in
            loadVoices()
            refreshVoicesInBackgroundIfNeeded()
        }
    }

    private struct VoiceListItem: Identifiable {
        let id: String
        let voice: TTSVoice?
        let isSection: Bool
        let sectionTitle: String

        static func section(_ title: String) -> VoiceListItem {
            VoiceListItem(id: "section_\(title)", voice: nil, isSection: true, sectionTitle: title)
        }

        static func voice(_ voice: TTSVoice) -> VoiceListItem {
            VoiceListItem(id: voice.id, voice: voice, isSection: false, sectionTitle: "")
        }
    }

    private var hasMultipleQualityTiers: Bool {
        let nonDefaultVoices = availableVoices.filter { !$0.isDefault }
        let qualities = Set(nonDefaultVoices.map { $0.quality })
        return qualities.count > 1
    }

    private var voicesWithSections: [VoiceListItem] {
        var items: [VoiceListItem] = []
        var currentQuality: VoiceQuality?

        let showSeparators = hasMultipleQualityTiers

        for voice in availableVoices {
            if showSeparators && !voice.isDefault && voice.quality != currentQuality {
                currentQuality = voice.quality
                let title: String
                switch voice.quality {
                case .premium:
                    title = NSLocalizedString("── Premium ──", comment: "Voice quality section")
                case .enhanced:
                    title = NSLocalizedString("── Enhanced ──", comment: "Voice quality section")
                case .standard:
                    title = NSLocalizedString("── Standard ──", comment: "Voice quality section")
                }
                items.append(.section(title))
            }
            items.append(.voice(voice))
        }

        return items
    }

    private func loadVoices() {
        let service = TTSFactory.makeService(for: appState.selectedTTSProvider)
        availableVoices = service.availableVoices()

        if !availableVoices.contains(where: { $0.id == appState.selectedTTSVoice }) {
            if let defaultVoice = availableVoices.first(where: { $0.isDefault }) {
                appState.selectedTTSVoice = defaultVoice.id
            } else if let firstVoice = availableVoices.first {
                appState.selectedTTSVoice = firstVoice.id
            }
        }
    }

    private func refreshVoicesInBackgroundIfNeeded() {
        guard appState.selectedTTSProvider == .elevenLabs else { return }
        guard TTSVoiceCache.shared.isCacheExpired(for: .elevenLabs) else { return }

        Task {
            await ElevenLabsTTS.fetchAndCacheVoices(readingReference: true)
            loadVoices()
        }
    }

    private func refreshVoices() {
        guard appState.selectedTTSProvider == .elevenLabs else { return }

        isRefreshing = true
        Task {
            refreshFailed = !(await ElevenLabsTTS.fetchAndCacheVoices(readingReference: true))
            loadVoices()
            isRefreshing = false
        }
    }

    private func voiceDisplayName(_ voice: TTSVoice) -> String {
        if voice.language.isEmpty ||
           appState.selectedTTSProvider == .openAI ||
           appState.selectedTTSProvider == .gemini {
            return voice.name
        } else {
            return "\(voice.name) (\(voice.language))"
        }
    }
}

/// Audio output device picker for TTS (speaker selection)
struct AudioOutputDevicePicker: View {
    @Bindable var appState: AppState
    @State private var availableDevices: [AudioOutputDevice] = []

    var body: some View {
        Picker("Audio Output", selection: $appState.selectedAudioOutputDeviceUID) {
            ForEach(availableDevices) { device in
                Text(device.name).tag(device.uid)
            }
        }
        .onAppear {
            loadDevices()
        }
        .onReceive(NotificationCenter.default.publisher(for: AudioOutputManager.devicesDidChangeNotification)) { _ in loadDevices() }
    }

    private func loadDevices() {
        availableDevices = AudioOutputManager.shared.availableOutputDevices()

        if !availableDevices.contains(where: { $0.uid == appState.selectedAudioOutputDeviceUID }) {
            appState.selectedAudioOutputDeviceUID = ""
        }
    }
}
