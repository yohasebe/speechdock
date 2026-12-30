import Foundation
@preconcurrency import AVFoundation
import CoreAudio

/// Shared controller for TTS audio playback and word highlighting
/// Used by all TTS service implementations to eliminate code duplication
@MainActor
final class TTSAudioPlaybackController: NSObject {

    // MARK: - State

    private(set) var isSpeaking = false
    private(set) var isPaused = false
    private var audioPlayer: AVAudioPlayer?
    private var audioEngine: AVAudioEngine?
    private var audioPlayerNode: AVAudioPlayerNode?
    private var timePitchNode: AVAudioUnitTimePitch?
    private var audioFile: AVAudioFile?

    /// Current playback rate (0.25 to 4.0, default 1.0)
    private(set) var currentPlaybackRate: Float = 1.0
    private var tempFileURL: URL?
    private var playbackGeneration = UUID()
    private var playbackStartTime: AVAudioTime?
    private var audioDuration: TimeInterval = 0

    /// Audio output device UID (empty string = system default)
    var outputDeviceUID: String = ""

    // MARK: - Callbacks

    var onPlaybackStarted: (() -> Void)?
    var onFinishSpeaking: ((Bool) -> Void)?
    var onError: ((Error) -> Void)?

    // MARK: - Public Methods

    /// Play audio data with the given file extension
    func playAudio(data: Data, fileExtension: String) throws {
        playbackGeneration = UUID()
        // Stop any existing playback but preserve prepared text data
        audioPlayer?.stop()
        audioPlayer = nil
        stopAudioEngine()
        cleanupTempFile()
        isSpeaking = false
        isPaused = false
        audioDuration = 0

        // Save to temp file
        tempFileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("tts_\(UUID().uuidString).\(fileExtension)")

        guard let tempURL = tempFileURL else {
            throw TTSError.notGenerated
        }

        do {
            try data.write(to: tempURL)
            // Use AVAudioEngine for custom output devices.
            if !outputDeviceUID.isEmpty {
                try playWithAudioEngine(url: tempURL)
            } else {
                try playWithAudioPlayer(url: tempURL)
            }
        } catch {
            stopPlayback()
            throw error
        }

    }

    /// Play audio using AVAudioPlayer (simple, uses system default output)
    private func playWithAudioPlayer(url: URL) throws {
        audioPlayer = try AVAudioPlayer(contentsOf: url)
        audioPlayer?.delegate = self
        audioPlayer?.enableRate = true
        audioPlayer?.rate = currentPlaybackRate
        audioPlayer?.prepareToPlay()

        audioDuration = audioPlayer?.duration ?? 0
        isSpeaking = true
        isPaused = false
        audioPlayer?.play()

        // Notify that playback has started
        onPlaybackStarted?()

    }

    /// Play audio using AVAudioEngine (supports custom output device)
    private func playWithAudioEngine(url: URL) throws {
        let engine = AVAudioEngine()
        let playerNode = AVAudioPlayerNode()
        let timePitch = AVAudioUnitTimePitch()

        // Set initial playback rate
        timePitch.rate = currentPlaybackRate
        // Higher overlap values (3-32) improve audio quality for time stretching
        // Default is 8, using 16 for better voice quality during rate changes
        timePitch.overlap = 16

        engine.attach(playerNode)
        engine.attach(timePitch)

        let file = try AVAudioFile(forReading: url)
        audioDuration = Double(file.length) / file.processingFormat.sampleRate

        // Connect: playerNode → timePitch → mainMixer
        engine.connect(playerNode, to: timePitch, format: file.processingFormat)
        // The engine starts on a selected output device only with an explicit format here.
        engine.connect(timePitch, to: engine.mainMixerNode, format: file.processingFormat)

        // Set output device if specified
        if !outputDeviceUID.isEmpty {
            try setOutputDevice(uid: outputDeviceUID, for: engine)
        }

        try engine.start()

        audioEngine = engine
        audioPlayerNode = playerNode
        timePitchNode = timePitch
        audioFile = file

        // Schedule the entire file with .dataPlayedBack completion type
        let generation = playbackGeneration
        playerNode.scheduleFile(file, at: nil, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.playbackGeneration == generation else { return }
                self.audioEngineDidFinishPlaying()
            }
        }

        isSpeaking = true
        isPaused = false
        playerNode.play()
        playbackStartTime = playerNode.lastRenderTime

        // Notify that playback has started
        onPlaybackStarted?()

    }

    /// Set the output device for an AVAudioEngine
    private func setOutputDevice(uid: String, for engine: AVAudioEngine) throws {
        guard let device = AudioOutputManager.shared.device(withUID: uid) else {
            throw AudioOutputError.deviceNotFound
        }

        guard device.id != 0 else { return }  // System default, no need to set

        let outputNode = engine.outputNode
        guard let audioUnit = outputNode.audioUnit else {
            throw AudioOutputError.failedToSetDevice(0)
        }

        var deviceID = device.id
        let status = AudioUnitSetProperty(
            audioUnit,
            kAudioOutputUnitProperty_CurrentDevice,
            kAudioUnitScope_Global,
            0,
            &deviceID,
            UInt32(MemoryLayout<AudioDeviceID>.size)
        )

        guard status == noErr else {
            throw AudioOutputError.failedToSetDevice(status)
        }
    }

    /// Called when AVAudioEngine finishes playing
    private func audioEngineDidFinishPlaying() {
        stopAudioEngine()
        // File has been fully read (completionCallbackType: .dataPlayedBack),
        // so it is safe to delete now.
        cleanupTempFile()
        isSpeaking = false
        isPaused = false
        onFinishSpeaking?(true)
    }

    /// Stop and clean up AVAudioEngine
    private func stopAudioEngine() {
        audioPlayerNode?.stop()
        audioEngine?.stop()
        audioPlayerNode = nil
        timePitchNode = nil
        audioEngine = nil
        audioFile = nil
        playbackStartTime = nil
    }

    /// Pause playback
    func pause() {
        guard isSpeaking, !isPaused else { return }

        if audioEngine != nil {
            audioPlayerNode?.pause()
        } else {
            audioPlayer?.pause()
        }

        isPaused = true
    }

    /// Resume playback
    func resume() {
        guard isSpeaking, isPaused else { return }

        if audioEngine != nil {
            audioPlayerNode?.play()
        } else {
            audioPlayer?.play()
        }

        isPaused = false
    }

    /// Set playback rate dynamically (0.25 to 4.0)
    /// Can be called during playback for real-time speed adjustment
    func setPlaybackRate(_ rate: Float) {
        let clampedRate = max(0.25, min(4.0, rate))
        currentPlaybackRate = clampedRate

        // Update active playback
        if audioEngine != nil {
            timePitchNode?.rate = clampedRate
        } else if let player = audioPlayer {
            player.rate = clampedRate
        }
    }

    /// Stop playback and reset state
    func stopPlayback() {
        playbackGeneration = UUID()

        // Stop AVAudioPlayer if in use
        audioPlayer?.stop()
        audioPlayer = nil

        // Stop AVAudioEngine if in use
        stopAudioEngine()

        // Clean up temp file immediately
        cleanupTempFile()

        isSpeaking = false
        isPaused = false
        audioDuration = 0
    }

    /// Clean up temporary audio file
    private func cleanupTempFile() {
        if let url = tempFileURL {
            try? FileManager.default.removeItem(at: url)
            tempFileURL = nil
        }
    }

}

// MARK: - AVAudioPlayerDelegate

extension TTSAudioPlaybackController: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard audioPlayer === player else { return }
            cleanupTempFile()
            isSpeaking = false
            isPaused = false
            onFinishSpeaking?(flag)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            guard audioPlayer === player else { return }
            cleanupTempFile()
            isSpeaking = false
            isPaused = false
            if let error = error {
                onError?(error)
            }
        }
    }
}
