import Foundation

/// Error types for translation services
enum TranslationError: LocalizedError {
    case apiError(String)
    case networkError(String)
    case noTextProvided
    case languageNotSupported(LanguageCode)
    case translationUnavailable(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .apiError(let message), .networkError(let message), .translationUnavailable(let message):
            return message
        case .noTextProvided:
            return NSLocalizedString("There is no text to translate.", comment: "Translation error")
        case .languageNotSupported(let language):
            return String(format: NSLocalizedString("This language is not supported: %@", comment: "Translation error"), language.displayName)
        case .cancelled:
            return NSLocalizedString("The translation was cancelled.", comment: "Translation error")
        }
    }

    static func alreadyInTarget(_ languageName: String) -> TranslationError {
        .translationUnavailable(String(format: NSLocalizedString("The text is already in %@. Choose a different target language.", comment: "Translation error"), languageName))
    }

    static var languagePackMissing: TranslationError {
        .translationUnavailable(NSLocalizedString("The language pack is not installed. Download it in System Settings > General > Language & Region > Translation Languages.", comment: "Translation error"))
    }

    static var notAvailable: TranslationError {
        .translationUnavailable(NSLocalizedString("Translation is not available. Please try again.", comment: "Translation error"))
    }
}

/// Translation result
struct TranslationResult {
    let originalText: String
    let translatedText: String
    let sourceLanguage: LanguageCode?
    let targetLanguage: LanguageCode
    let provider: TranslationProvider
}

/// Protocol for translation services
@MainActor
protocol TranslationServiceProtocol: AnyObject {
    /// The provider this service represents
    var provider: TranslationProvider { get }

    /// Translate text to target language
    /// - Parameters:
    ///   - text: The text to translate
    ///   - targetLanguage: The language to translate to
    ///   - sourceLanguage: Optional source language (nil for auto-detect)
    /// - Returns: TranslationResult containing original and translated text
    func translate(
        text: String,
        to targetLanguage: LanguageCode,
        from sourceLanguage: LanguageCode?
    ) async throws -> TranslationResult

    /// Check if translation to/from a language pair is available
    /// - Parameters:
    ///   - sourceLanguage: Source language (nil for auto-detect)
    ///   - targetLanguage: Target language
    /// - Returns: true if translation is available
    func isAvailable(from sourceLanguage: LanguageCode?, to targetLanguage: LanguageCode) async -> Bool

    /// Cancel any ongoing translation
    func cancel()
}

/// Factory for creating translation services
@MainActor
enum TranslationFactory {
    static func makeService(for provider: TranslationProvider, model: String? = nil) -> TranslationServiceProtocol {
        switch provider {
        case .macOS:
            // macOS Translation direct API is available starting macOS 26
            #if compiler(>=6.1)
            if #available(macOS 26.0, *) {
                return MacOSTranslation()
            } else {
                return MacOSTranslationFallback()
            }
            #else
            return MacOSTranslationFallback()
            #endif
        case .openAI:
            return LLMTranslation(provider: .openAI, model: model)
        case .gemini:
            return LLMTranslation(provider: .gemini, model: model)
        case .grok:
            return LLMTranslation(provider: .grok, model: model)
        }
    }

    /// Check if macOS native translation is available (requires macOS 26+)
    static var isMacOSTranslationAvailable: Bool {
        #if compiler(>=6.1)
        if #available(macOS 26.0, *) {
            return true
        }
        return false
        #else
        return false
        #endif
    }

    /// Whether a provider can translate now: macOS by its version, the others by their key.
    static func canUse(_ provider: TranslationProvider) -> Bool {
        guard let key = provider.envKeyName else { return isMacOSTranslationAvailable }
        return APIKeyManager.shared.hasAPIKey(for: key)
    }

    /// Get the best available translation provider based on target language and API key availability
    /// - Parameters:
    ///   - targetLanguage: The language to translate to
    ///   - preferredProvider: User's preferred provider (if any)
    /// - Returns: The best available provider
    static func bestAvailableProvider(
        for targetLanguage: LanguageCode,
        preferredProvider: TranslationProvider?
    ) -> TranslationProvider {
        selection(for: targetLanguage, preferredProvider: preferredProvider).provider
    }

    static func selection(for targetLanguage: LanguageCode, preferredProvider: TranslationProvider?,
                          savedModel: String = "") -> TranslationSelection {
        TranslationSelection.resolve(preferred: preferredProvider, target: targetLanguage,
                                     savedModel: savedModel, macOSAvailable: isMacOSTranslationAvailable, hasAPIKey: { provider in
            guard let key = provider.envKeyName else { return true }
            return APIKeyManager.shared.hasAPIKey(for: key)
        }, isAPIKeySet: { provider in
            guard let key = provider.envKeyName else { return true }
            if case .notSet = APIKeyManager.shared.keyStatus(for: key) { return false }
            return true
        })
    }

}

// MARK: - API Retry Helper

/// Helper for translation API requests with retry logic
enum TranslationAPIHelper {
    private static let retryableStatusCodes: Set<Int> = [429, 500, 502, 503, 504]
    private static let maxRetries = 3

    /// Perform an API request with automatic retry for transient errors
    static func performRequest(_ request: URLRequest, providerName: String) async throws -> (Data, HTTPURLResponse) {
        var lastError: Error?

        for attempt in 0..<maxRetries {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)

                guard let httpResponse = response as? HTTPURLResponse else {
                    throw TranslationError.networkError(ServiceStatusMessage.unexpectedResponse)
                }

                APIKeyManager.shared.noteResponse(statusCode: httpResponse.statusCode, providerName: providerName)


                if httpResponse.statusCode == 200 {
                    return (data, httpResponse)
                }

                if retryableStatusCodes.contains(httpResponse.statusCode) {
                    if attempt < maxRetries - 1 {
                        let delay = UInt64(pow(2.0, Double(attempt))) * 1_000_000_000
                        try await Task.sleep(nanoseconds: delay)
                        dprint("\(providerName) Translation: Retry \(attempt + 1)/\(maxRetries) after HTTP \(httpResponse.statusCode)")

                        continue
                    }
                }

                throw TranslationError.apiError(ServiceStatusMessage.text(for: httpResponse.statusCode, body: String(data: data, encoding: .utf8)))

            } catch let error as TranslationError {
                throw error
            } catch {
                lastError = error

                if attempt < maxRetries - 1 {
                    let delay = UInt64(pow(2.0, Double(attempt))) * 1_000_000_000
                    try await Task.sleep(nanoseconds: delay)
                    continue
                }
            }
        }

        if let error = lastError {
            throw TranslationError.networkError(error.localizedDescription)
        }

        throw TranslationError.networkError(ServiceStatusMessage.connectionLost)
    }
}
