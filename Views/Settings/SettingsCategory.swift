import SwiftUI

/// Categories for the unified settings sidebar
enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case general
    case speechToText
    case textToSpeech
    case translation
    case subtitle
    case textReplacement
    case shortcuts
    case apiKeys
    case about

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .general: return NSLocalizedString("General", comment: "Settings category")
        case .speechToText: return NSLocalizedString("Transcription", comment: "Settings category")
        case .textToSpeech: return NSLocalizedString("Speech", comment: "Settings category")
        case .translation: return NSLocalizedString("Translation", comment: "Settings category")
        case .subtitle: return NSLocalizedString("Subtitles", comment: "Settings category")
        case .textReplacement: return NSLocalizedString("Text Replacement", comment: "Settings category")
        case .shortcuts: return NSLocalizedString("Shortcuts", comment: "Settings category")
        case .apiKeys: return NSLocalizedString("API Keys", comment: "Settings category")
        case .about: return NSLocalizedString("About", comment: "Settings category")
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape.fill"
        case .speechToText: return "mic.fill"
        case .textToSpeech: return "speaker.wave.2.fill"
        case .translation: return "translate"
        case .subtitle: return "captions.bubble.fill"
        case .textReplacement: return "textformat"
        case .shortcuts: return "keyboard.fill"
        case .apiKeys: return "key.fill"
        case .about: return "info"
        }
    }
}

extension SettingsCategory {
    var color: Color {
        switch self {
        case .general, .shortcuts, .about: return Palette.slate
        case .speechToText: return Palette.recording
        case .textToSpeech: return Palette.accent
        case .translation: return Palette.teal
        case .subtitle: return Palette.violet
        case .textReplacement: return Palette.ochre
        case .apiKeys: return Palette.umber
        }
    }
}

/// Observable navigation state for settings window
/// Allows WindowManager to navigate to a specific category when the window is already open
@Observable
@MainActor
final class SettingsNavigation {
    var selectedCategory: SettingsCategory? = .general
}
