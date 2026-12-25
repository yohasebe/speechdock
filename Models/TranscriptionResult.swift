import Foundation

struct TranscriptionResult {
    let text: String
    let confidence: Double?
    let languageCode: String?

    init(text: String, confidence: Double? = nil, languageCode: String? = nil) {
        self.text = text
        self.confidence = confidence
        self.languageCode = languageCode
    }
}

enum STTError: LocalizedError {
    case networkError(Error)
    case apiError(String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .networkError(let error):
            return error.localizedDescription
        case .apiError(let message):
            return message
        case .emptyResponse:
            return NSLocalizedString("No speech could be recognized.", comment: "File transcription error")
        }
    }
}
