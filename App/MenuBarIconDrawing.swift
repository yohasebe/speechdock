import AppKit

/// Draws the menu bar icon while SpeechDock is recording or speaking. The icon keeps the
/// menu bar's own black or white, so it stays readable on any wallpaper, and the activity
/// is a coloured dot with an outline of the same black or white.
enum MenuBarIconDrawing {
    /// `phase` moves the pulse; nil draws a steady icon.
    static func active(_ icon: NSImage, dot: NSColor, isDark: Bool, phase: Double?) -> NSImage {
        let foreground: NSColor = isDark ? .white : .black
        let opacity = phase.map { 0.75 + 0.25 * sin($0) } ?? 1
        let image = NSImage(size: icon.size, flipped: false) { rect in
            tinted(icon, with: foreground).draw(in: rect, from: .zero, operation: .sourceOver, fraction: opacity)
            let outline = NSRect(x: rect.maxX - 9, y: rect.minY, width: 9, height: 9)
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(ovalIn: outline.insetBy(dx: -1.75, dy: -1.75)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            foreground.setFill()
            NSBezierPath(ovalIn: outline).fill()
            dot.setFill()
            NSBezierPath(ovalIn: outline.insetBy(dx: 1.25, dy: 1.25)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    static func tinted(_ icon: NSImage, with color: NSColor) -> NSImage {
        let image = NSImage(size: icon.size, flipped: false) { rect in
            icon.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        image.isTemplate = false
        return image
    }
}
