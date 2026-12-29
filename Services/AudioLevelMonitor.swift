import Foundation
import Combine

/// Monitors audio input levels for visualization and noise floor detection
@MainActor
final class AudioLevelMonitor: ObservableObject {
    static let shared = AudioLevelMonitor()

    /// Current audio level (0.0 to 1.0)
    @Published private(set) var level: Float = 0.0

    /// Peak level with decay (0.0 to 1.0)
    @Published private(set) var peakLevel: Float = 0.0

    /// Estimated noise floor level (0.0 to 1.0)
    @Published private(set) var noiseFloor: Float = 0.0

    /// Whether audio is currently being monitored
    @Published private(set) var isActive: Bool = false

    /// Whether sound has come in since `start`. A device that was just opened, such as a
    /// Bluetooth headset, sends silence at first.
    @Published private(set) var hasInput = false
    private var startTime = Date()
    /// Audio without any sound counts as input after this time, for a device that sends silence by itself.
    private let maxInputWait: TimeInterval = 1.5

    // Smoothing parameters
    private let smoothingFactor: Float = 0.3  // Higher = more responsive
    private let peakDecayRate: Float = 0.95   // How fast peak decays

    // Noise floor tracking
    private var recentLevels: [Float] = []
    private let noiseFloorWindowSize = 50  // ~1 second at typical update rate
    private let noiseFloorPercentile: Float = 0.1  // Use 10th percentile as noise floor

    // Pending-update state, accessed under `lock` from both the audio
    // callback thread (nonisolated) and the main actor, so it lives in a
    // Sendable box outside this class's MainActor isolation.
    private final class PendingLevelBox: @unchecked Sendable {
        private let lock = NSLock()
        private var level: Float?
        private var isScheduled = false
        private var hasSound = false

        /// Store the latest level. Returns true if the caller must schedule
        /// a main-actor drain, false if one is already scheduled.
        func storeLevel(_ newLevel: Float, hasSound newSound: Bool) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            level = newLevel
            if newSound { hasSound = true }
            if isScheduled { return false }
            isScheduled = true
            return true
        }

        /// Take the latest level and clear the scheduled flag.
        func takeLevel() -> (level: Float, hasSound: Bool)? {
            lock.lock()
            defer { lock.unlock() }
            defer { isScheduled = false; level = nil; hasSound = false }
            return level.map { ($0, hasSound) }
        }
    }
    nonisolated private let pendingBox = PendingLevelBox()

    private init() {}

    /// Update the audio level from raw samples
    /// - Parameter samples: Audio samples (typically 16kHz mono float)
    /// This method is nonisolated to allow calling from audio callback threads,
    /// but dispatches the actual update to the main actor.
    nonisolated func updateLevel(from samples: [Float]) {
        guard !samples.isEmpty else { return }

        // Calculate RMS (Root Mean Square) for more accurate level
        // Do the computation on the calling thread to avoid blocking main thread
        let sumOfSquares = samples.reduce(0.0) { $0 + $1 * $1 }
        let rms = sqrt(sumOfSquares / Float(samples.count))

        // Convert to decibels and normalize to 0-1 range
        // Typical speech is around -20dB to -6dB
        let db = 20 * log10(max(rms, 0.0001))
        let normalizedLevel = max(0, min(1, (db + 50) / 50))  // -50dB to 0dB range

        // Coalesce updates: buffers arrive ~50x/sec, so spawning a Task per
        // buffer is wasteful. Keep only the latest level and hop to the main
        // actor at most once per pending update.
        let box = pendingBox
        guard box.storeLevel(normalizedLevel, hasSound: rms > 0) else { return }

        // Dispatch to main actor for UI updates
        Task { @MainActor in
            guard let (normalizedLevel, hasSound) = box.takeLevel() else { return }
            if self.isActive, !self.hasInput, hasSound || Date().timeIntervalSince(self.startTime) > self.maxInputWait {
                self.hasInput = true
            }

            // Apply smoothing
            self.level = self.level * (1 - self.smoothingFactor) + normalizedLevel * self.smoothingFactor

            // Update peak with decay
            if self.level > self.peakLevel {
                self.peakLevel = self.level
            } else {
                self.peakLevel *= self.peakDecayRate
            }

            // Track noise floor (sliding window of recent levels)
            self.recentLevels.append(self.level)
            if self.recentLevels.count > self.noiseFloorWindowSize {
                self.recentLevels.removeFirst()
            }
            self.updateNoiseFloor()
        }
    }

    /// Update noise floor estimate based on recent levels
    private func updateNoiseFloor() {
        guard recentLevels.count >= 10 else { return }

        // Sort levels and take the lower percentile as noise floor
        let sorted = recentLevels.sorted()
        let index = Int(Float(sorted.count) * noiseFloorPercentile)
        noiseFloor = sorted[max(0, min(index, sorted.count - 1))]
    }

    /// Calculate recommended VAD threshold based on noise floor
    /// Returns a value between 0.25 and 0.75, rounded to 2 decimal places
    func recommendedVADThreshold() -> Double {
        // Base threshold + adjustment for noise
        // Higher noise floor = higher threshold needed
        let baseThreshold: Float = 0.4
        let noiseAdjustment = noiseFloor * 0.5  // Scale noise contribution
        let threshold = min(0.75, max(0.25, baseThreshold + noiseAdjustment))
        // Round to 2 decimal places to avoid API "max decimal places exceeded" error
        return (Double(threshold) * 100).rounded() / 100
    }

    /// Calculate recommended silence duration based on noise characteristics
    /// Returns milliseconds (300-800ms range)
    func recommendedSilenceDuration() -> Int {
        // Higher noise = need longer silence to confirm end of speech
        let baseDuration: Float = 400
        let noiseAdjustment = noiseFloor * 400  // Up to 400ms additional
        return Int(min(800, max(300, baseDuration + noiseAdjustment)))
    }

    /// The recording being monitored. A recording that ends late does not stop the next one.
    private weak var owner: AnyObject?

    /// Start monitoring
    func start(for owner: AnyObject) {
        self.owner = owner
        isActive = true
        hasInput = false
        startTime = Date()
        level = 0
        peakLevel = 0
        recentLevels.removeAll()
        noiseFloor = 0
    }

    /// Stop monitoring
    func stop(for owner: AnyObject) {
        guard self.owner === owner else { return }
        self.owner = nil
        isActive = false
        hasInput = false
        level = 0
        peakLevel = 0
        recentLevels.removeAll()
        noiseFloor = 0
    }

    /// Reset levels without changing active state
    func reset() {
        level = 0
        peakLevel = 0
        recentLevels.removeAll()
        noiseFloor = 0
    }
}
