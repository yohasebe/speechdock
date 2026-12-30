import SwiftUI

/// Subtitle overlay view for displaying real-time transcription
struct SubtitleOverlayView: View {
    @Environment(AppState.self) var appState
    @State private var showControls = false
    @State private var showLanguageMenu = false

    /// Height for each line of text (font size + line spacing)
    private var lineHeight: CGFloat {
        appState.subtitleFontSize * 1.4
    }

    /// Detect if text is primarily RTL (Arabic, Hebrew, etc.)
    /// Uses character counting to handle mixed LTR/RTL content
    private func isRTLText(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }

        var rtlCount = 0
        var ltrCount = 0

        for scalar in text.unicodeScalars {
            let value = scalar.value
            // RTL scripts: Arabic, Hebrew, Syriac, Thaana, etc.
            // Arabic: 0x0600-0x06FF, 0x0750-0x077F, 0x08A0-0x08FF, 0xFB50-0xFDFF, 0xFE70-0xFEFF
            // Hebrew: 0x0590-0x05FF, 0xFB1D-0xFB4F
            if (0x0590...0x05FF).contains(value) ||
               (0x0600...0x06FF).contains(value) ||
               (0x0750...0x077F).contains(value) ||
               (0x08A0...0x08FF).contains(value) ||
               (0xFB1D...0xFB4F).contains(value) ||
               (0xFB50...0xFDFF).contains(value) ||
               (0xFE70...0xFEFF).contains(value) {
                rtlCount += 1
            }
            // Basic Latin letters (A-Z, a-z) and extended Latin
            else if (0x0041...0x005A).contains(value) ||  // A-Z
                    (0x0061...0x007A).contains(value) ||  // a-z
                    (0x00C0...0x024F).contains(value) {   // Latin Extended
                ltrCount += 1
            }
            // CJK characters count as LTR for alignment purposes
            else if (0x4E00...0x9FFF).contains(value) ||  // CJK Unified
                    (0x3040...0x309F).contains(value) ||  // Hiragana
                    (0x30A0...0x30FF).contains(value) ||  // Katakana
                    (0xAC00...0xD7AF).contains(value) {   // Hangul
                ltrCount += 1
            }
        }

        // RTL if more than 50% of directional characters are RTL
        let total = rtlCount + ltrCount
        return total > 0 && rtlCount > total / 2
    }

    /// Maximum height for the text area based on max lines setting
    private var maxTextHeight: CGFloat {
        lineHeight * CGFloat(appState.subtitleMaxLines)
    }

    /// Whether the top fade mask should be applied (only when text exceeds max lines)
    private func needsTopFade(_ text: String, fontSize: CGFloat = 0, maxLines: Int = 0) -> Bool {
        let effectiveFontSize: CGFloat = fontSize > 0 ? fontSize : appState.subtitleFontSize
        let effectiveMaxLines: Int = maxLines > 0 ? maxLines : appState.subtitleMaxLines
        let lineCount = text.components(separatedBy: .newlines)
            .map { line in
                let charWidth: CGFloat = effectiveFontSize * 0.55
                let availableWidth: CGFloat = max(NSScreen.main?.frame.width ?? 800, 400) - 88
                return max(1, Int(ceil(CGFloat(line.count) * charWidth / availableWidth)))
            }
            .reduce(0, +)
        return lineCount > effectiveMaxLines
    }

    /// Text to display in the subtitle
    private var displayText: String {
        if appState.subtitleTranslationEnabled && !appState.subtitleTranslatedText.isEmpty {
            return appState.subtitleTranslatedText
        }
        return appState.subtitleText
    }

    /// Original text (for dual display mode)
    private var originalText: String {
        appState.subtitleText
    }

    var body: some View {
        // The window takes the height of the box, so that nothing invisible lies over other windows.
        // Its own height, not the window's: the text area would otherwise get only what the window has left.
        subtitleContent
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                SubtitleOverlayManager.shared.fitHeight($0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)  // The box is dark in both appearances.
        .overlay(alignment: .top) {
            WindowDragHandle(color: .white.withAlphaComponent(0.85), size: CGSize(width: 56, height: 5))
                .frame(height: 16)
                .padding(.horizontal, 44)
                .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var subtitleContent: some View {
        // Use subtitleText which only contains text from current recording session
        let text = displayText.trimmingCharacters(in: .whitespacesAndNewlines)
        let original = originalText.trimmingCharacters(in: .whitespacesAndNewlines)
        let isRTL = isRTLText(text)
        let textAlignment: TextAlignment = isRTL ? .trailing : .leading
        let frameAlignment: Alignment = isRTL ? .trailing : .leading

        // The header stays without text, so that a recording can be started from it
        if appState.subtitleModeEnabled || !text.isEmpty {
            VStack(alignment: isRTL ? .trailing : .leading, spacing: 8) {
                // Header with recording indicator and controls
                headerView

                // Original text (shown when dual display is enabled)
                if appState.subtitleShowOriginal && appState.subtitleTranslationEnabled && !original.isEmpty && text != original {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            Text(original)
                                .font(.system(size: appState.subtitleFontSize * 0.7, weight: .regular))
                                .foregroundColor(.white.opacity(appState.subtitleOpacity * 0.6))
                                .multilineTextAlignment(textAlignment)
                                .frame(maxWidth: .infinity, alignment: frameAlignment)
                                .id("originalText")
                        }
                        .frame(maxHeight: appState.subtitleFontSize * 0.7 * 1.4 * 2)
                        .mask(
                            LinearGradient(
                                gradient: Gradient(stops: [
                                    .init(color: needsTopFade(original, fontSize: appState.subtitleFontSize * 0.7, maxLines: 2) ? .clear : .black, location: 0),
                                    .init(color: .black, location: 0.15),
                                    .init(color: .black, location: 1.0)
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .onChange(of: original) { _, _ in
                            withAnimation(.easeOut(duration: 0.15)) {
                                proxy.scrollTo("originalText", anchor: .bottom)
                            }
                        }
                        .onAppear {
                            proxy.scrollTo("originalText", anchor: .bottom)
                        }
                    }
                }

                // Scrollable transcription text area
                if !text.isEmpty {
                    ScrollViewReader { proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            Text(text)
                                .font(.system(size: appState.subtitleFontSize, weight: .medium))
                                .foregroundColor(.white.opacity(appState.subtitleOpacity))
                                .multilineTextAlignment(textAlignment)
                                .frame(maxWidth: .infinity, alignment: frameAlignment)
                                .id("subtitleText")
                        }
                        .frame(maxHeight: maxTextHeight)
                        .mask(
                            // Fade out at the top only when text exceeds max lines (scrollable)
                            LinearGradient(
                                gradient: Gradient(stops: [
                                    .init(color: needsTopFade(text) ? .clear : .black, location: 0),
                                    .init(color: .black, location: 0.1),
                                    .init(color: .black, location: 1.0)
                                ]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .onChange(of: text) { _, _ in
                            // Smooth scroll to bottom when text changes
                            withAnimation(.easeOut(duration: 0.15)) {
                                proxy.scrollTo("subtitleText", anchor: .bottom)
                            }
                        }
                        .onAppear {
                            // Initial scroll to bottom
                            proxy.scrollTo("subtitleText", anchor: .bottom)
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: frameAlignment)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(appState.subtitleBackgroundOpacity))
            )
            // The edge keeps the box visible over a dark screen.
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.35), lineWidth: 1))
        }
    }

    @ViewBuilder
    private var headerView: some View {
        HStack(spacing: 12) {
            Button { appState.subtitleModeEnabled = false } label: {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
            }
            .buttonStyle(.plain)
            .help("Close subtitles")
            .accessibilityLabel("Close subtitles")

            // Record and stop button (left side)
            recordButton
            if appState.isRecordingActive && !appState.isHearing {
                ProgressView().controlSize(.small).colorScheme(.dark)
                    .accessibilityLabel("Preparing the microphone...")
            } else if appState.isRecordingActive {
                RecordingWaveform(barCount: 16, color: .white.opacity(0.7))
                if appState.subtitleTranslationEnabled && appState.subtitleTranslationState.isTranslating {
                    ProgressView().controlSize(.small).colorScheme(.dark)
                }
            }

            Spacer()

            // Inline controls (shown when expanded) - excludes translation toggle
            if showControls {
                inlineControls
            }

            // Translation toggle - always visible
            translationToggle

            // Toggle controls visibility button
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showControls.toggle()
                }
            } label: {
                Image(systemName: showControls ? "chevron.up" : "slider.horizontal.3")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.65))
            }
            .buttonStyle(.plain)
            .help(showControls ? "Hide controls" : "Show controls")

            // Reset position button (shown when using custom position)
            if appState.subtitleUseCustomPosition {
                Button {
                    SubtitleOverlayManager.shared.resetToPresetPosition()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.65))
                }
                .buttonStyle(.plain)
                .help("Reset to default position")
            }
        }
        .frame(height: 24)
    }

    private var recordButton: some View {
        let isRecording = appState.isRecordingActive
        let isFinishing = appState.isTranscriptionBusy && !isRecording
        return Button { isRecording ? appState.stopActiveRecording() : appState.startRecording() } label: {
            HStack(spacing: 6) {
                Image(systemName: isRecording ? "stop.fill" : "mic.fill").font(.system(size: 11))
                Text(isRecording ? "Stop" : "Record").font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(Palette.recording, in: RoundedRectangle(cornerRadius: 7))
            .opacity(isFinishing ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isFinishing)
        .help(appState.hotKeyService?.sttKeyCombo.displayString ?? "")
    }

    /// Translation toggle that's always visible in header
    @ViewBuilder
    private var translationToggle: some View {
        @Bindable var appState = appState

        HStack(spacing: 6) {
            // Translation toggle button
            Button {
                appState.subtitleTranslationEnabled.toggle()
            } label: {
                Image(systemName: "translate")
                    .font(.system(size: 13))
                    .foregroundColor(appState.subtitleTranslationEnabled ? .white : .white.opacity(0.65))
            }
            .buttonStyle(.plain)
            .disabled(appState.isSTTLanguageSameAsTranslationTarget && !appState.subtitleTranslationEnabled)
            .help(appState.isSTTLanguageSameAsTranslationTarget && !appState.subtitleTranslationEnabled
                  ? "The spoken language is already the target language"
                  : appState.subtitleTranslationEnabled ? "Disable translation" : "Enable translation")

            // Provider and language selector
            // Also shown when STT language matches target (so user can pick a different target)
            if appState.subtitleTranslationEnabled || appState.isSTTLanguageSameAsTranslationTarget {
                // Provider selector
                SubtitleProviderMenu(appState: appState)

                Text("→")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.3))

                // Language selector
                SubtitleLanguageMenu(appState: appState)
            }
        }
    }

    @ViewBuilder
    private var inlineControls: some View {
        @Bindable var appState = appState

        HStack(spacing: 14) {
            // Font size control
            HStack(spacing: 4) {
                Image(systemName: "textformat.size")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.7))

                HStack(spacing: 3) {
                    Button {
                        if appState.subtitleFontSize > 18 {
                            appState.subtitleFontSize -= 2
                        }
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Smaller")
                    .accessibilityLabel("Smaller")

                    Text("\(Int(appState.subtitleFontSize))")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                        .frame(width: 24)

                    Button {
                        if appState.subtitleFontSize < 48 {
                            appState.subtitleFontSize += 2
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Larger")
                    .accessibilityLabel("Larger")
                }
            }

            // Max lines control
            HStack(spacing: 4) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.7))

                HStack(spacing: 3) {
                    Button {
                        if appState.subtitleMaxLines > 2 {
                            appState.subtitleMaxLines -= 1
                        }
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("Fewer Lines")
                    .accessibilityLabel("Fewer Lines")

                    Text("\(appState.subtitleMaxLines)")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                        .frame(width: 14)

                    Button {
                        if appState.subtitleMaxLines < 8 {
                            appState.subtitleMaxLines += 1
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .help("More Lines")
                    .accessibilityLabel("More Lines")
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .trailing)))
    }
}

/// Language menu that shows only available languages for macOS translation
struct SubtitleLanguageMenu: View {
    @Bindable var appState: AppState
    @State private var availableLanguages: [LanguageCode] = []
    @State private var isLoading = true

    var body: some View {
        Menu {
            if isLoading {
                Text("Loading...")
            } else if availableLanguages.isEmpty {
                Text("No languages available")
            } else {
                ForEach(availableLanguages) { language in
                    Button {
                        appState.translationTargetLanguage = language
                    } label: {
                        HStack {
                            Text(language.displayName)
                            if language == appState.translationTargetLanguage {
                                Spacer()
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text(appState.translationTargetLanguage.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .task {
            await loadAvailableLanguages()
        }
        .onChange(of: appState.effectiveTranslationProvider) { _, _ in
            Task {
                await loadAvailableLanguages()
            }
        }
    }

    private func loadAvailableLanguages() async {
        isLoading = true
        availableLanguages = await appState.effectiveTranslationProvider.availableTranslationLanguages()

        // If current selection is not available, switch to first available
        if !availableLanguages.contains(appState.translationTargetLanguage),
           let first = availableLanguages.first {
            appState.translationTargetLanguage = first
        }

        isLoading = false
    }
}

/// Provider menu for subtitle translation
struct SubtitleProviderMenu: View {
    @Bindable var appState: AppState

    /// Available providers (with API keys and OS support)
    private var availableProviders: [TranslationProvider] {
        TranslationProvider.allCases.filter { provider in
            // macOS provider requires macOS 26+ for contextual translation
            if provider == .macOS {
                #if compiler(>=6.1)
                if #available(macOS 26.0, *) {
                    return true
                }
                #endif
                return false
            }
            return provider.isAvailable || hasAPIKey(for: provider)
        }
    }

    /// Check if API key is available for a provider
    private func hasAPIKey(for provider: TranslationProvider) -> Bool {
        guard let envKey = provider.envKeyName else { return true }
        return APIKeyManager.shared.hasAPIKey(for: envKey)
    }

    var body: some View {
        Menu {
            ForEach(availableProviders) { provider in
                Button {
                    appState.translationProvider = provider
                } label: {
                    HStack {
                        Text(provider.displayName)
                        if provider == appState.effectiveTranslationProvider {
                            Spacer()
                            Image(systemName: "checkmark")
                        }
                    }
                }
                .disabled(!hasAPIKey(for: provider) && provider.requiresAPIKey)
            }
        } label: {
            HStack(spacing: 4) {
                Text(appState.effectiveTranslationProvider.displayName)
                if let reason = appState.effectiveTranslationSelection.fallbackReason {
                    Text(reason)
                }
            }
            .font(.system(size: 12))
            .foregroundColor(.white.opacity(0.8))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Translation provider")
    }
}
