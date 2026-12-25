import AppKit
import ApplicationServices

/// Access to other apps through the Accessibility API and simulated key presses.
/// From macOS 27.3 the user can allow it for every app or only for chosen ones, and
/// System Settings lists it under System & App Protection Override. The app is built
/// with an earlier SDK too, so the newer option keys are looked up when it runs.
enum AppControlAccess {
    private static let targetKey = constant("kAXTrustedCheckOptionTargetBundleIdentifier")
    private static let allApps = constant("kAXTrustedCheckTargetAllApplications")

    static func constant(_ name: String) -> CFString? {
        let anyLoadedImage = UnsafeMutableRawPointer(bitPattern: -2)  // RTLD_DEFAULT
        return dlsym(anyLoadedImage, name)?
            .assumingMemoryBound(to: Unmanaged<CFString>?.self).pointee?.takeUnretainedValue()
    }

    /// Whether the user can allow chosen apps only.
    static var isPerApp: Bool { targetKey != nil && allApps != nil }

    /// Whether access is allowed for every app, or for at least one where the user can choose.
    static var isGranted: Bool { AXIsProcessTrusted() }

    static var coversAllApps: Bool {
        guard let allApps else { return isGranted }
        return check(allApps, prompt: false)
    }

    /// Whether `app` may be controlled. Without a choice of apps the answer is left to
    /// the general permission, which callers check first.
    static func allows(_ app: NSRunningApplication) -> Bool {
        guard isPerApp, let bundleID = app.bundleIdentifier else { return true }
        return check(bundleID as CFString, prompt: false)
    }

    /// Asks the user to allow control of `app`.
    static func request(for app: NSRunningApplication) {
        guard isPerApp, let bundleID = app.bundleIdentifier else { return }
        _ = check(bundleID as CFString, prompt: true)
    }

    /// Asks the user to allow access, which also lists SpeechDock in System Settings.
    static func request() {
        guard isPerApp, !isGranted, let allApps else { return }
        _ = check(allApps, prompt: true)
    }

    private static func check(_ target: CFString, prompt: Bool) -> Bool {
        guard let targetKey else { return isGranted }
        return AXIsProcessTrustedWithOptions([
            targetKey: target,
            kAXTrustedCheckOptionPrompt.takeUnretainedValue(): prompt
        ] as CFDictionary)
    }

    /// The name of the permission in System Settings.
    static var settingName: String {
        isPerApp
            ? NSLocalizedString("System & App Protection Override", comment: "Permission name, macOS 27.3 and later")
            : NSLocalizedString("Accessibility", comment: "Permission name")
    }
}
