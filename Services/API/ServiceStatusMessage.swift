import Foundation

/// What to tell the user when a cloud service still fails after the retries.
enum ServiceStatusMessage {
    static func text(for statusCode: Int, body: String?) -> String {
        switch statusCode {
        case 429:
            return NSLocalizedString("Rate limit exceeded. Please wait a moment and try again.", comment: "Cloud service error")
        case 503:
            return NSLocalizedString("Service temporarily unavailable. Please try again later.", comment: "Cloud service error")
        case 500, 502, 504:
            return NSLocalizedString("Server error. Please try again later.", comment: "Cloud service error")
        default:
            return "HTTP \(statusCode): \(body ?? "Unknown error")"
        }
    }
}
