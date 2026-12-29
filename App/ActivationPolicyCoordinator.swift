import AppKit

/// Tracks user-facing windows; auxiliary overlays never register here.
@MainActor
final class ActivationPolicyCoordinator {
    static let shared = ActivationPolicyCoordinator { policy in
        // Tests open and close many panels; none of them belongs in the Dock.
        guard !RuntimeContext.isUnitTestHost else { return }
        NSApp.setActivationPolicy(policy)
    }

    private let windows = NSHashTable<NSWindow>.weakObjects()
    private(set) var policy: NSApplication.ActivationPolicy = .accessory
    private let applyPolicy: (NSApplication.ActivationPolicy) -> Void

    init(applyPolicy: @escaping (NSApplication.ActivationPolicy) -> Void) {
        self.applyPolicy = applyPolicy
    }

    func windowWillShow(_ window: NSWindow) {
        windows.add(window)
        updatePolicy()
    }

    func windowDidHide(_ window: NSWindow) {
        windows.remove(window)
        updatePolicy()
    }

    func updatePolicy() {
        policy = windows.allObjects.isEmpty ? .accessory : .regular
        applyPolicy(policy)
    }
}
