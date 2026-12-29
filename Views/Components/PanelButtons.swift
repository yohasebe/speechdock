import SwiftUI

/// The shape and colour of a panel button; the parts of a split button share one.
private struct PanelButtonSurface: ViewModifier {
    let isMain: Bool
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        content
            .font(.system(size: 13, weight: isMain ? .medium : .regular))
            .foregroundStyle(isMain ? Color.white : Color.primary)
            .frame(height: 30)
            .background(isMain ? Palette.accent : Palette.control, in: RoundedRectangle(cornerRadius: 8))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Highlights the part under the pointer.
private struct PanelPartStyle: ButtonStyle {
    var padding: CGFloat = 11
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .lineLimit(1)
            .padding(.horizontal, padding)
            .frame(height: 30)
            .background(Color.primary.opacity(configuration.isPressed ? 0.14 : isHovered ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

struct PanelButton<Label: View>: View {
    var isMain = false
    let action: () -> Void
    @ViewBuilder let label: Label

    var body: some View {
        Button(action: action) { HStack(spacing: 4) { label } }
            .buttonStyle(PanelPartStyle())
            .modifier(PanelButtonSurface(isMain: isMain))
    }
}

/// A button with an arrow beside it that opens a menu about the same action.
struct PanelSplitButton<Label: View, Items: View>: View {
    var isMain = false
    let menuName: LocalizedStringKey
    var canAct = true
    var shortcut: CustomShortcut?
    let action: () -> Void
    @ViewBuilder let label: Label
    @ViewBuilder let items: Items

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if let shortcut {
                    Button(action: action) { HStack(spacing: 4) { label } }.applyCustomShortcut(shortcut).help(shortcut.displayString)
                } else {
                    Button(action: action) { HStack(spacing: 4) { label } }
                }
            }
            .buttonStyle(PanelPartStyle())
            .disabled(!canAct)
            .opacity(canAct ? 1 : 0.45)
            Rectangle()
                .fill(isMain ? Color.white.opacity(0.3) : Color.primary.opacity(0.15))
                .frame(width: 1, height: 15)
            Menu { items } label: {
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(PanelPartStyle(padding: 8))
            .fixedSize()
            .help(menuName)
            .accessibilityLabel(menuName)
        }
        .modifier(PanelButtonSurface(isMain: isMain))
    }
}

/// The panel's main control, always in the middle of the bottom row.
struct RoundButton: View {
    let title: LocalizedStringKey
    let symbol: String
    let color: Color
    var isActive = false
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 38, height: 38)
                .background(color.opacity(isHovered ? 0.88 : 1), in: Circle())
                .padding(5)
                .overlay { Circle().strokeBorder(color.opacity(isActive ? 0.5 : 0.25), lineWidth: 3) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .onHover { isHovered = $0 }
        .accessibilityLabel(title)
    }
}

/// The last seconds of sound coming in, newest at the right.
struct RecordingWaveform: View {
    var barCount = 26
    var color = Palette.recording
    @ObservedObject private var monitor = AudioLevelMonitor.shared
    @State private var samples: [CGFloat] = []
    private let clock = Timer.publish(every: 0.08, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 2.5) {
            ForEach(0..<barCount, id: \.self) { index in
                let offset = index - (barCount - samples.count)
                Capsule()
                    .fill(color)
                    .frame(width: 2.5, height: 3 + 21 * (offset >= 0 ? samples[offset] : 0))
            }
        }
        .frame(height: 24)
        .onReceive(clock) { _ in
            samples.append(min(1, max(0, CGFloat(monitor.level))))
            if samples.count > barCount { samples.removeFirst(samples.count - barCount) }
        }
        .accessibilityHidden(true)
    }
}

/// Keys drawn as on a keyboard.
struct KeyCap: View {
    let keys: String

    var body: some View {
        Text(verbatim: keys)
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 7)
            .frame(height: 22)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 5))
            .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(Color.primary.opacity(0.16)) }
            .fixedSize()
    }
}

/// A white symbol on a coloured tile; wide symbols shrink to keep the same margin.
struct SymbolTile: View {
    let symbol: String
    let color: Color

    var body: some View {
        Image(systemName: symbol)
            .resizable()
            .scaledToFit()
            .fontWeight(.medium)
            .foregroundStyle(.white)
            .frame(width: 13, height: 12)
            .frame(width: 21, height: 21)
            .background(color, in: RoundedRectangle(cornerRadius: 5.5))
            .accessibilityHidden(true)
    }

    /// The tile as an image, for menus.
    @MainActor
    static func image(symbol: String, color: Color) -> NSImage? {
        let isDark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let key = "\(symbol) \(color) \(isDark)"
        if let image = images[key] { return image }
        let renderer = ImageRenderer(content: SymbolTile(symbol: symbol, color: color)
            .environment(\.colorScheme, isDark ? .dark : .light))
        renderer.scale = 2
        images[key] = renderer.nsImage
        return renderer.nsImage
    }

    @MainActor private static var images: [String: NSImage] = [:]
}
