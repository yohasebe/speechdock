import Foundation

/// Audio recorded before a service can take it. It is sent in the order it was recorded:
/// what comes in while the first part is being sent joins the end.
@MainActor
final class PendingAudio {
    private let limit: Int
    private var chunks: [Data] = []
    private var isHolding = false
    private var session = 0

    /// `limit` is in bytes. The oldest audio is dropped beyond it.
    init(limit: Int) {
        self.limit = limit
    }

    /// Keeps new audio until `send`, after what is already kept. Stops a `send` in progress.
    func hold() {
        session += 1
        isHolding = true
    }

    /// Drops the audio and keeps no more.
    func clear() {
        session += 1
        chunks.removeAll()
        isHolding = false
    }

    /// Whether the audio was kept. The caller sends it otherwise.
    func keep(_ data: Data) -> Bool {
        guard isHolding else { return false }
        chunks.append(data)
        var size = chunks.reduce(0) { $0 + $1.count }
        while size > limit, chunks.count > 1 { size -= chunks.removeFirst().count }
        return true
    }

    /// Sends the audio kept, with a short pause between chunks so the connection keeps up.
    func send(_ send: (Data) -> Void) async {
        let session = session
        while !chunks.isEmpty {
            send(chunks.removeFirst())
            try? await Task.sleep(for: .milliseconds(10))
            guard session == self.session else { return }
        }
        isHolding = false
    }

    /// Waits for the audio still kept when `send` was interrupted by a lost connection.
    func waitUntilSent() async {
        while isHolding, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(25)) }
    }
}
