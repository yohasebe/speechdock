import Foundation
@preconcurrency import AVFoundation

/// OpenAI speech. The text is read part by part (SpeechParts, OpenAISpeech) and each
/// part is checked before it is heard, so playback starts with the first part while
/// the rest is being made.
@MainActor
final class OpenAITTS: NSObject, TTSService {
    private let synthesis = SynthesisLifecycle()
    weak var delegate: TTSDelegate?

    var isSpeaking: Bool {
        useStreamingMode ? streamingPlayer.isSpeaking : playbackController.isSpeaking
    }
    var isPaused: Bool {
        useStreamingMode ? streamingPlayer.isPaused : playbackController.isPaused
    }

    var selectedVoice: String = "alloy"
    var selectedModel: String = OpenAISpeech.model
    var selectedSpeed: Double = 1.0  // Playback speed; saved audio stays at 1.0x
    var selectedLanguage: String = ""  // "" = Auto (OpenAI auto-detects from text)
    var audioOutputDeviceUID: String = "" {
        didSet {
            playbackController.outputDeviceUID = audioOutputDeviceUID
            streamingPlayer.outputDeviceUID = audioOutputDeviceUID
        }
    }

    /// Play each part as soon as it is ready (default), or make all of them first
    var useStreamingMode: Bool = true

    private(set) var lastAudioData: Data?
    var audioFileExtension: String { useStreamingMode ? "m4a" : "mp3" }

    var supportsSpeedControl: Bool { false }

    private let apiKeyManager = APIKeyManager.shared
    private let playbackController = TTSAudioPlaybackController()
    private let streamingPlayer = StreamingAudioPlayer()

    /// Parts of a text read at the same time
    private static let concurrentParts = 2

    /// Accumulated PCM data for saving (streaming mode)
    private var accumulatedPCMData = Data()

    /// The streamed speech being made, so that requests under way can be given up
    private var streaming: Task<Void, Error>?

    /// Whether a part was left out of the current speech because it was not read as written
    private var leftOutPart = false

    override init() {
        super.init()
        setupPlaybackController()
        setupStreamingPlayer()
    }

    private func setupPlaybackController() {
        playbackController.onPlaybackStarted = { [weak self] in
            guard let self = self else { return }
            self.delegate?.ttsDidStartSpeaking(self)
        }
        playbackController.onWordHighlight = { [weak self] range, text in
            guard let self = self else { return }
            self.delegate?.tts(self, willSpeakRange: range, of: text)
        }
        playbackController.onFinishSpeaking = { [weak self] success in
            guard let self = self else { return }
            self.delegate?.tts(self, didFinishSpeaking: success)
        }
        playbackController.onError = { [weak self] error in
            guard let self = self else { return }
            self.delegate?.tts(self, didFailWithError: error)
        }
    }

    private func setupStreamingPlayer() {
        streamingPlayer.onPlaybackStarted = { [weak self] in
            guard let self = self else { return }
            dprint("OpenAI TTS: Streaming playback started")

            self.delegate?.ttsDidStartSpeaking(self)
        }
        streamingPlayer.onPlaybackFinished = { [weak self] success in
            guard let self = self else { return }
            if self.leftOutPart {
                self.delegate?.tts(self, didFailWithError: TTSError.misread(NSLocalizedString(
                    "Part of the text was left out because the voice did not read it as written.",
                    comment: "OpenAI TTS left out a part")))
            } else {
                self.delegate?.tts(self, didFinishSpeaking: success)
            }
        }
        streamingPlayer.onError = { [weak self] error in
            guard let self = self else { return }
            // Playback has ended, so the parts still being made would not be heard
            self.giveUpSynthesis()
            self.delegate?.tts(self, didFailWithError: error)
        }
    }

    func speak(text: String) async throws {
        guard !text.isEmpty else {
            throw TTSError.noTextProvided
        }

        guard let apiKey = await apiKeyManager.apiKey(for: .openAI) else {
            throw TTSError.apiError(apiKeyManager.unavailableReason(for: .openAI))
        }

        stop()

        if useStreamingMode {
            let task = Task { try await speakStreaming(text: text, apiKey: apiKey) }
            streaming = task
            try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
            }
        } else {
            try await speakNonStreaming(text: text, apiKey: apiKey)
        }
    }

    /// Reads `parts` a few at a time and hands over each one's audio in the order of the
    /// text; nil for a part that was not read as written, or an error if all are needed.
    private func read(_ parts: [String], format: OpenAISpeech.Format, apiKey: String, needsAll: Bool,
                      onPart: (Data?) throws -> Void) async throws {
        let generation = synthesis.generation
        let voice = Self.validVoiceIds.contains(selectedVoice) ? selectedVoice : "alloy"
        let requests = try parts.map {
            try OpenAISpeech.request(for: $0, voice: voice, format: format, apiKey: apiKey)
        }
        try await withThrowingTaskGroup(of: (Int, Data?).self) { group in
            var next = 0
            var turn = 0
            var ready: [Int: Data?] = [:]
            func startNext(in group: inout ThrowingTaskGroup<(Int, Data?), Error>) {
                guard next < parts.count else { return }
                let index = next, part = parts[index], request = requests[index]
                next += 1
                group.addTask {
                    (index, try await OpenAISpeech.read(part, request: request) {
                        try await TTSAPIHelper.performRequest($0, providerName: "OpenAI").0
                    })
                }
            }
            for _ in 0..<Self.concurrentParts { startNext(in: &group) }
            while let (index, audio) = try await group.next() {
                // Nothing more is asked for once the speech is stopped or cannot be complete
                try synthesis.check(generation)
                if needsAll, audio == nil { throw Self.notReadAsWritten }
                startNext(in: &group)
                ready.updateValue(audio, forKey: index)
                while let audio = ready.removeValue(forKey: turn) {
                    turn += 1
                    try onPart(audio)
                }
            }
        }
    }

    private static func speakableParts(of text: String, startShort: Bool) throws -> [String] {
        let parts = SpeechParts.split(text, startShort: startShort).filter(OpenAISpeech.isSpeakable)
        guard !parts.isEmpty else { throw TTSError.noTextProvided }
        return parts
    }

    private static var notReadAsWritten: TTSError {
        .misread(NSLocalizedString("The voice did not read the text as written. Please try again.",
                                   comment: "OpenAI TTS did not read the text"))
    }

    /// Starts playing with the first part while the following ones are made
    private func speakStreaming(text: String, apiKey: String) async throws {
        let generation = synthesis.generation
        try synthesis.check(generation)
        let parts = try Self.speakableParts(of: text, startShort: true)
        accumulatedPCMData = Data()
        leftOutPart = false

        streamingPlayer.setPlaybackRate(Float(selectedSpeed))
        try streamingPlayer.startStreaming()

        do {
            try await read(parts, format: .pcm16, apiKey: apiKey, needsAll: false) { audio in
                guard let audio else {
                    leftOutPart = true
                    return
                }
                streamingPlayer.appendData(audio)
                accumulatedPCMData.append(audio)
            }
            try synthesis.check(generation)
            guard !accumulatedPCMData.isEmpty else { throw Self.notReadAsWritten }

            streamingPlayer.finishStream()
            dprint("OpenAI TTS: \(parts.count) parts, \(accumulatedPCMData.count) bytes")

            // Keep complete audio only, so that saving never reuses speech with a gap
            if !leftOutPart, let m4aData = await convertPCMToM4A(accumulatedPCMData) {
                try synthesis.check(generation)
                lastAudioData = m4aData
            }
            try synthesis.check(generation)
            accumulatedPCMData = Data()
        } catch {
            guard synthesis.generation == generation else { throw CancellationError() }
            // Mid-stream failure: stop the player, free buffered audio, and notify the delegate
            streamingPlayer.stop()
            accumulatedPCMData = Data()
            delegate?.tts(self, didFailWithError: error)
            throw error
        }
    }

    /// Makes the whole audio before playing it; every part must be read as written
    private func speakNonStreaming(text: String, apiKey: String) async throws {
        let generation = synthesis.generation
        try synthesis.check(generation)
        let parts = try Self.speakableParts(of: text, startShort: false)
        playbackController.prepareText(text)

        var files: [Data] = []
        try await read(parts, format: .mp3, apiKey: apiKey, needsAll: true) { audio in
            if let audio { files.append(audio) }
        }
        try synthesis.check(generation)
        let data = MP3Joiner.join(files)
        lastAudioData = data

        playbackController.setPlaybackRate(Float(selectedSpeed))
        try playbackController.playAudio(data: data, fileExtension: "mp3")
    }

    func pause() {
        if useStreamingMode {
            streamingPlayer.pause()
        } else {
            playbackController.pause()
        }
    }

    func resume() {
        if useStreamingMode {
            streamingPlayer.resume()
        } else {
            playbackController.resume()
        }
    }

    /// Ends requests and retries under way and frees the audio kept for saving
    private func giveUpSynthesis() {
        synthesis.invalidate()
        streaming?.cancel()
        streaming = nil
        accumulatedPCMData = Data()
    }

    func stop() {
        giveUpSynthesis()
        streamingPlayer.stop()
        playbackController.stopPlayback()
    }

    /// Set playback rate dynamically during playback (0.25 to 4.0)
    func setPlaybackRate(_ rate: Float) {
        if useStreamingMode {
            streamingPlayer.setPlaybackRate(rate)
        } else {
            playbackController.setPlaybackRate(rate)
        }
    }

    func clearAudioCache() {
        lastAudioData = nil
        accumulatedPCMData = Data()
    }

    /// Valid OpenAI voice IDs
    private static let validVoiceIds: Set<String> = [
        "alloy", "ash", "ballad", "coral", "echo", "fable",
        "onyx", "nova", "sage", "shimmer", "verse", "marin", "cedar"
    ]

    func availableVoices() -> [TTSVoice] {
        [
            TTSVoice(id: "alloy", name: "Alloy", language: "en", isDefault: true),
            TTSVoice(id: "ash", name: "Ash", language: "en"),
            TTSVoice(id: "ballad", name: "Ballad", language: "en"),
            TTSVoice(id: "cedar", name: "Cedar", language: "en"),
            TTSVoice(id: "coral", name: "Coral", language: "en"),
            TTSVoice(id: "echo", name: "Echo", language: "en"),
            TTSVoice(id: "fable", name: "Fable", language: "en"),
            TTSVoice(id: "marin", name: "Marin", language: "en"),
            TTSVoice(id: "nova", name: "Nova", language: "en"),
            TTSVoice(id: "onyx", name: "Onyx", language: "en"),
            TTSVoice(id: "sage", name: "Sage", language: "en"),
            TTSVoice(id: "shimmer", name: "Shimmer", language: "en"),
            TTSVoice(id: "verse", name: "Verse", language: "en")
        ]
    }

    func availableModels() -> [TTSModelInfo] {
        [
            TTSModelInfo(id: OpenAISpeech.model, name: "GPT Audio 1.5", description: "Expressive, multilingual", isDefault: true)
        ]
    }

    func speedRange() -> ClosedRange<Double> {
        0.25...4.0  // Local playback rate
    }

    // MARK: - Audio Conversion Helpers

    /// Convert PCM data to M4A (AAC) format for saving
    private func convertPCMToM4A(_ pcmData: Data) async -> Data? {
        // First convert PCM to WAV (add header) using shared utility
        let wavData = AudioConverter.createWAVFromPCM(pcmData)

        // Then convert WAV to M4A using AudioConverter
        return await AudioConverter.convertToAAC(inputData: wavData, inputExtension: "wav")
    }
}
