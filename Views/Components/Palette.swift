import AppKit
import SwiftUI

/// The app's colours. Colour marks recording, playback, the main action and
/// status; everything else is neutral.
enum Palette {
    static let accent = color(light: 0x40_69_96, dark: 0x50_78_A3)
    static let recording = color(light: 0xBD_57_4D, dark: 0xC4_6B_61)
    static let ready = color(light: 0x5E_96_74, dark: 0x6F_A8_85)

    /// Behind the text and the controls.
    static let window = Color(nsColor: windowNS)
    static let windowNS = nsColor(light: 0xEC_ED_F0, dark: 0x21_22_26)
    /// The sheet that holds text or a group of settings.
    static let card = Color(nsColor: cardNS)
    static let cardNS = nsColor(light: 0xFF_FF_FF, dark: 0x2D_2E_33)
    static let line = Color.primary.opacity(0.10)
    static let control = Color.primary.opacity(0.06)

    // Settings categories
    static let slate = color(light: 0x85_8A_94, dark: 0x74_79_83)
    static let teal = color(light: 0x57_91_94, dark: 0x4F_84_87)
    static let violet = color(light: 0x78_73_A8, dark: 0x70_6B_9E)
    static let ochre = color(light: 0xC2_91_5C, dark: 0xAE_82_52)
    static let umber = color(light: 0x94_80_6B, dark: 0x87_74_61)

    private static func color(light: Int, dark: Int) -> Color { Color(nsColor: nsColor(light: light, dark: dark)) }

    private static func nsColor(light: Int, dark: Int) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
    }
}
