import Foundation

/// Audio that was made for a text, kept to be played or saved again.
struct KeptSpeech {
    let key: TTSAudioCacheKey
    let audio: Data
    let fileExtension: String
    /// The speed already in the audio
    let speed: Double
}

/// Plays audio that was already made, in place of the service that made it.
@MainActor
final class SpeechReplay: TTSService {
    weak var delegate: TTSDelegate?

    var isSpeaking: Bool { player.isSpeaking }
    var isPaused: Bool { player.isPaused }
    var selectedVoice = ""
    var selectedModel = ""
    var selectedSpeed: Double = 1.0
    var selectedLanguage = ""
    var audioOutputDeviceUID = "" {
        didSet { player.outputDeviceUID = audioOutputDeviceUID }
    }
    var useStreamingMode: Bool { get { false } set {} }
    var supportsSpeedControl: Bool { true }

    let lastAudioData: Data?
    let lastAudioSpeed: Double
    let audioFileExtension: String

    private let player = TTSAudioPlaybackController()

    init(_ kept: KeptSpeech) {
        lastAudioData = kept.audio
        lastAudioSpeed = kept.speed
        audioFileExtension = kept.fileExtension
        player.onPlaybackStarted = { [weak self] in
            guard let self else { return }
            self.delegate?.ttsDidStartSpeaking(self)
        }
        player.onFinishSpeaking = { [weak self] success in
            guard let self else { return }
            self.delegate?.tts(self, didFinishSpeaking: success)
        }
        player.onError = { [weak self] error in
            guard let self else { return }
            self.delegate?.tts(self, didFailWithError: error)
        }
    }

    func speak(text: String) async throws {
        guard let lastAudioData else { throw TTSError.notGenerated }
        player.prepareText(text)
        player.setPlaybackRate(Self.playbackRate(for: selectedSpeed, audioSpeed: lastAudioSpeed))
        try player.playAudio(data: lastAudioData, fileExtension: audioFileExtension)
    }

    func pause() { player.pause() }
    func resume() { player.resume() }
    func stop() { player.stopPlayback() }
    func setPlaybackRate(_ rate: Float) { player.setPlaybackRate(Self.playbackRate(for: Double(rate), audioSpeed: lastAudioSpeed)) }
    func clearAudioCache() {}
    func availableVoices() -> [TTSVoice] { [] }
    func availableModels() -> [TTSModelInfo] { [] }
    func speedRange() -> ClosedRange<Double> { 0.25...4.0 }
}
