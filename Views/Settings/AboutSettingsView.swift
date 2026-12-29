import SwiftUI

struct AboutSettingsView: View {
    @ObservedObject private var updater = SparkleUpdater.shared
    private let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
            Text(verbatim: "SpeechDock")
                .font(.title2.weight(.semibold))
            Text(String(format: NSLocalizedString("Version %@", comment: "About"), version))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Button("Check for Updates...") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
                .padding(.vertical, 12)
            HStack(spacing: 16) {
                link("Documentation", "https://yohasebe.github.io/speechdock/")
                link("Release Notes", "https://github.com/yohasebe/speechdock/releases")
            }
            HStack(spacing: 16) {
                Text("Support Development").foregroundStyle(.secondary)
                link("GitHub Sponsors", "https://github.com/sponsors/yohasebe")
                link("Buy Me a Coffee", "https://buymeacoffee.com/yohasebe")
                link("Ko-fi", "https://ko-fi.com/yohasebe")
            }
            Text(verbatim: "© 2026 Yoichiro Hasebe")
                .foregroundStyle(.secondary)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func link(_ title: LocalizedStringKey, _ address: String) -> some View {
        if let url = URL(string: address) { Link(title, destination: url) }
    }
}
