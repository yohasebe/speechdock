import SwiftUI

@Observable
final class PermissionSetupReason { var message: String? }

/// Shown at first launch, and when a feature needs a permission it does not have.
struct PermissionSetupView: View {
    var reason = PermissionSetupReason()
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    PermissionRows()
                } header: {
                    Text(reason.message ?? NSLocalizedString("Allow only what you use. You can change this later in Settings > General.", comment: "Permission setup introduction"))
                        .font(.body)
                        .fontWeight(.regular)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 6)
                } footer: {
                    PermissionNote()
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            HStack {
                Spacer()
                Button("Done", action: onDone)
                    .tint(Palette.accent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(EdgeInsets(top: 0, leading: 20, bottom: 20, trailing: 20))
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// What each permission is for, and the way to allow it.
struct PermissionRows: View {
    var service = PermissionService.shared

    var body: some View {
        row("mic.fill", Palette.recording, NSLocalizedString("Microphone", comment: "Permission name"),
            use: NSLocalizedString("Transcribing what you say", comment: "Microphone permission use"),
            status: service.microphoneStatus) {
            if service.microphoneStatus == .notRequested {
                Task { await service.requestMicrophone() }
            } else {
                service.openMicrophoneSettings()
            }
        }
        row("macwindow.on.rectangle", Palette.accent, AppControlAccess.settingName,
            use: NSLocalizedString("Pasting into other apps and speaking text selected in them", comment: "Accessibility permission use"),
            status: service.accessibilityStatus, action: service.openAccessibilitySettings)
        row("rectangle.dashed.badge.record", Palette.violet, NSLocalizedString("Screen Recording", comment: "Permission name"),
            use: NSLocalizedString("Speaking text on the screen, recording the sound of this Mac and previewing windows", comment: "Screen recording permission use"),
            status: service.screenRecordingGranted ? .granted : .notGranted, action: service.openScreenRecordingSettings)
    }

    private func row(_ symbol: String, _ color: Color, _ name: String, use: String, status: PermissionAccessStatus, action: @escaping () -> Void) -> some View {
        SettingsRow {
            HStack(spacing: 11) {
                SymbolTile(symbol: symbol, color: color)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: name)
                    Text(verbatim: use).font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } control: {
            if status == .granted {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark").foregroundStyle(Palette.ready)
                    Text(verbatim: status.label).foregroundStyle(.secondary)
                }
            } else {
                HStack(spacing: 10) {
                    if status != .notRequested, status != .notGranted {
                        Text(verbatim: status.label).foregroundStyle(.secondary)
                    }
                    Button(status == .notRequested ? "Allow..." : "Open System Settings...", action: action)
                        .fixedSize()
                }
            }
        }
    }
}

struct PermissionNote: View {
    var body: some View {
        SettingsNote("If Screen Recording still does not work after you allow it, quit and reopen SpeechDock.")
    }
}
