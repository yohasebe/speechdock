import Foundation

extension Task where Success == Void, Failure == Never {
    /// Waits for the task, and cancels it when the waiting task is cancelled.
    func finishForwardingCancellation() async {
        await withTaskCancellationHandler { await value } onCancel: { cancel() }
    }
}

/// Keeps trailing results alive until a provider has finished its stop handshake.
@MainActor
final class STTFinalization: RealtimeSTTDelegate {
    private(set) var text: String
    init(text: String) { self.text = text }

    /// Returns the text received so far when the service does not finish within `limit`.
    static func finish(_ service: RealtimeSTTService, initialText: String, limit: Duration = .seconds(10)) async -> String {
        let collector = STTFinalization(text: initialText)
        service.delegate = collector
        await wait(for: service, limit: limit)
        service.delegate = nil
        return collector.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Finishes the service and returns when its last results have been delivered, at the latest after `limit`.
    static func wait(for service: RealtimeSTTService, limit: Duration = .seconds(10)) async {
        await withCheckedContinuation { continuation in
            var isWaiting = true
            var timeout: Task<Void, Never>?
            var finishing: Task<Void, Never>?
            let resume = {
                guard isWaiting else { return }
                isWaiting = false
                timeout?.cancel()
                continuation.resume()
            }
            timeout = Task {
                guard (try? await Task.sleep(for: limit)) != nil else { return }
                service.stopListening()
                finishing?.cancel()
                resume()
            }
            finishing = Task {
                await service.finishListening()
                resume()
            }
        }
    }

    func realtimeSTT(_ service: RealtimeSTTService, didReceivePartialResult text: String) { self.text = text }
    func realtimeSTT(_ service: RealtimeSTTService, didReceiveFinalResult text: String) { self.text = text }
    func realtimeSTT(_ service: RealtimeSTTService, didFailWithError error: Error) {}
    func realtimeSTT(_ service: RealtimeSTTService, didChangeListeningState isListening: Bool) {}
}
