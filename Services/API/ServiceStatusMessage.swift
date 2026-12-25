import Foundation

/// What to tell the user when a cloud service cannot be used.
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
            return ["HTTP \(statusCode)", body].compactMap { $0 }.joined(separator: ": ")
        }
    }

    static var timedOut: String {
        NSLocalizedString("The service did not respond in time. Check your internet connection and try again.", comment: "Cloud service error")
    }

    static var connectionLost: String {
        NSLocalizedString("The connection to the service was lost. Check your internet connection and try again.", comment: "Cloud service error")
    }

    static var unexpectedResponse: String {
        NSLocalizedString("The service returned an unexpected response. Please try again.", comment: "Cloud service error")
    }

    static var requestNotPrepared: String {
        NSLocalizedString("The request to the service could not be prepared.", comment: "Cloud service error")
    }
}
