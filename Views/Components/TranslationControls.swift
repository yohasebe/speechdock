import SwiftUI

/// Translates a panel's text: one button names the language and translates, its
/// menu chooses the language and service. A shown translation offers the way back.
struct TranslationControls: View {
    @Bindable var appState: AppState
    let text: String
    var applySameLanguageGuard: Bool = true  // Disable translation when STT language == target (STT panel only)

    /// Available target languages for translation (excludes auto)
    /// For macOS provider, only show installed languages
    private var availableLanguages: [LanguageCode] {
        let allLanguages = LanguageCode.allCases.filter { $0 != .auto }

        // For macOS provider with cached data, only show installed languages
        if isMacOSProvider && appState.hasCachedMacOSTranslationLanguages {
            return allLanguages.filter { language in
                languageStatus(language) == 2  // 2 = installed
            }
        }

        return allLanguages
    }

    /// Whether we have enough text to translate
    /// Fewer characters than this are not worth a translation request.
    static let minimumTextLength = 3

    private var hasEnoughText: Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).count >= Self.minimumTextLength
    }

    /// Whether translation is in progress
    private var isTranslating: Bool {
        appState.translationState.isTranslating
    }

    /// Whether showing translated text
    private var isTranslated: Bool {
        appState.translationState.isTranslated
    }

    /// Whether using macOS provider
    private var isMacOSProvider: Bool {
        effectiveProvider == .macOS
    }

    /// Get language availability status from AppState cache
    private func languageStatus(_ language: LanguageCode) -> Int? {
        appState.macOSTranslationLanguageCache[language]
    }

    /// Whether the current target language is available for the selected provider
    private var isTargetLanguageAvailable: Bool {
        // For non-macOS providers, all languages are available
        guard isMacOSProvider else { return true }

        // For macOS, check if language is installed (status == 2)
        // If no cache yet, assume available (will be validated when translation runs)
        guard appState.hasCachedMacOSTranslationLanguages else { return true }

        return languageStatus(appState.translationTargetLanguage) == 2
    }

    /// Whether translation can be executed
    private var canTranslate: Bool {
        hasEnoughText && TranslationFactory.canUse(effectiveProvider) && isTargetLanguageAvailable && (!applySameLanguageGuard || !appState.isSTTLanguageSameAsTranslationTarget)
    }

    var body: some View {
        Group {
            if isTranslating {
                ProgressView().controlSize(.small)
                PanelButton { appState.cancelTranslation() } label: { Label("Cancel Translation", systemImage: "xmark") }
            } else if isTranslated {
                PanelButton { appState.revertToOriginalText() } label: { Label("Show Original", systemImage: "arrow.uturn.backward") }
            } else {
                translateMenu
            }
        }
        .fixedSize()
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // Re-check availability when app becomes active (after returning from System Settings)
            if isMacOSProvider {
                appState.refreshMacOSTranslationLanguageAvailability()
            }
        }
    }

    private var translateMenu: some View {
        PanelSplitButton(menuName: "Translation Settings", canAct: canTranslate, action: executeTranslation) {
            Label(translateTitle, systemImage: "translate")
            // The text goes to a service other than the chosen one, so it stays named where the title does not fit.
            if usesOtherProvider { Text(verbatim: "(\(effectiveProvider.displayName))") }
        } items: {
            PanelChoices(name: NSLocalizedString("Translate to", comment: "Translation menu"),
                         selection: Binding(get: { appState.translationTargetLanguage }, set: selectLanguage),
                         choices: availableLanguages.map { ($0, $0.displayName) })
            Divider()
            Menu("Provider") {
                PanelChoices(name: NSLocalizedString("Provider", comment: "Translation menu"),
                             selection: Binding(get: { effectiveProvider }, set: { appState.translationProvider = $0 }),
                             choices: TranslationProvider.allCases.filter(TranslationFactory.canUse).map { ($0, $0.displayName) })
                if let reason = appState.effectiveTranslationSelection.fallbackReason {
                    Text(reason)
                }
            }
            if isMacOSProvider {
                Button("Download Languages...") { showDownloadLanguagesHelp() }
                Button("Refresh Status") { appState.refreshMacOSTranslationLanguageAvailability() }
            } else {
                Menu("Model") {
                    PanelChoices(name: NSLocalizedString("Model", comment: "Translation menu"),
                                 selection: Binding(get: { currentModelID }, set: { appState.selectedTranslationModel = $0 }),
                                 choices: effectiveProvider.availableModels.map { ($0.id, $0.name) })
                }
            }
        }
        .help(translateButtonHelpText)
    }

    private var translateTitle: String {
        guard isTargetLanguageAvailable else { return NSLocalizedString("Translate", comment: "Translate button") }
        return String(format: NSLocalizedString("Translate to %@", comment: "Translate button"), appState.translationTargetLanguage.displayName)
    }

    private var usesOtherProvider: Bool { appState.effectiveTranslationSelection.fallbackReason != nil }

    private var currentModelID: String {
        let models = effectiveProvider.availableModels
        return (models.first { $0.id == appState.selectedTranslationModel } ?? models.first { $0.isDefault })?.id ?? ""
    }

    /// Help text for translate button based on current state
    private var translateButtonHelpText: String {
        if !TranslationFactory.canUse(effectiveProvider) {
            return NSLocalizedString("Requires macOS 26+", comment: "Translation fallback reason")
        }
        if !hasEnoughText {
            return String(format: NSLocalizedString("Enter at least %d characters to translate", comment: "Translate button help"),
                          Self.minimumTextLength)
        }
        if applySameLanguageGuard && appState.isSTTLanguageSameAsTranslationTarget {
            return NSLocalizedString("The spoken language is already the target language", comment: "Translate button help")
        }
        if !isTargetLanguageAvailable {
            return NSLocalizedString("Select a target language", comment: "Translate button help")
        }
        if let reason = appState.effectiveTranslationSelection.fallbackReason {
            return String(format: NSLocalizedString("Translates with %1$@. %2$@: %3$@", comment: "Translate button help; the service used, the chosen one and why it is not used"),
                          effectiveProvider.displayName, appState.translationProvider.displayName, reason)
        }
        return translateTitle
    }

    // MARK: - Helper Properties

    /// Get the effective provider (considering API key availability)
    private var effectiveProvider: TranslationProvider {
        appState.effectiveTranslationProvider
    }

    // MARK: - Actions

    /// Select target language (does NOT trigger translation)
    private func selectLanguage(_ language: LanguageCode) {
        // For macOS provider, check if language needs download
        if isMacOSProvider {
            if let status = languageStatus(language), status == 1 {
                // Language needs download - show alert with instructions
                showLanguageDownloadAlert(for: language)
                return
            }
        }

        // Revert to original if currently showing translation (same as provider change)
        if appState.translationState.isTranslated {
            appState.revertToOriginalText()
        }

        // Update the selected language
        appState.translationTargetLanguage = language
    }

    /// Execute translation to the currently selected language
    private func executeTranslation() {
        guard canTranslate else { return }
        appState.translateText(text, to: appState.translationTargetLanguage)
    }

    /// Show alert for language pack download
    private func showLanguageDownloadAlert(for language: LanguageCode) {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("Language Pack Required", comment: "Language download alert title")
        alert.informativeText = String(format: NSLocalizedString("The %@ language pack needs to be downloaded.\n\nPlease go to:\nSystem Settings → General → Language & Region → Translation Languages\n\nThen download \"%@\" and try again.", comment: "Language download alert message"), language.displayName, language.displayName)
        alert.alertStyle = .informational
        alert.addButton(withTitle: NSLocalizedString("Open System Settings", comment: "Open system settings button"))
        alert.addButton(withTitle: NSLocalizedString("Cancel", comment: "Cancel button"))

        WindowPresentation.alert(alert) { response in
            if response == .alertFirstButtonReturn { openSystemSettings() }
        }
    }

    /// Open System Settings app
    private func openSystemSettings() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
    }

    /// Show help for downloading language packs
    private func showDownloadLanguagesHelp() {
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("Download Translation Languages", comment: "Download languages help title")
        alert.informativeText = NSLocalizedString("To download language packs for offline translation:\n\n1. Open System Settings\n2. Go to General → Language & Region\n3. Scroll down to \"Translation Languages\"\n4. Download the languages you need\n\nAfter downloading, click \"Refresh Status\" to update the list.", comment: "Download languages help message")
        alert.alertStyle = .informational
        alert.addButton(withTitle: NSLocalizedString("Open System Settings", comment: "Open system settings button"))
        alert.addButton(withTitle: NSLocalizedString("OK", comment: "OK button"))

        WindowPresentation.alert(alert) { response in
            if response == .alertFirstButtonReturn { openSystemSettings() }
        }
    }
}
