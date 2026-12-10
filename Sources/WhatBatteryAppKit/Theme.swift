import SwiftUI
import AppKit

/// Shared visual constants so the app and its Pro plugins render one uniform
/// design. Colours, corner radii, and the like live here rather than being
/// re-derived per view, so a tweak lands everywhere at once.
public enum Theme {
    // MARK: - WhatX design tokens
    //
    // Shared with the other WhatX apps (WhatCable's redesign uses the same
    // values), so the suite reads as one family. Each colour has a light and a
    // dark value and switches with the system appearance.

    public enum Radius {
        /// Glass surfaces: the popover body, floating panels.
        public static let surface: CGFloat = 22
        /// Section cards and grouped cards.
        public static let card: CGFloat = 16
        /// Glance tiles in the popover.
        public static let tile: CGFloat = 18
        /// Small inset blocks inside a card (a reading, a hop).
        public static let inset: CGFloat = 11
        public static let badge: CGFloat = 5
    }

    /// Shared timings, so every hover and press moves at the same pace.
    public enum Motion {
        public static let hover: Double = 0.18
    }

    /// Titles and values sit slightly tight, about -0.01 em at the 14 to
    /// 15 pt sizes they use most.
    public static let tightTracking: CGFloat = -0.15

    /// The hero number sits tighter still (-0.025 em at 44 pt).
    public static let heroTracking: CGFloat = -1.1

    /// The hero tracking at a text scale, so the spacing grows with the
    /// figure instead of staying fixed in points.
    public static func heroTracking(scale: Double) -> CGFloat {
        heroTracking * CGFloat(scale)
    }

    public enum Spacing {
        public static let tight: CGFloat = 4
        public static let small: CGFloat = 8
        public static let medium: CGFloat = 12
        public static let large: CGFloat = 16
    }

    /// Corner radius for the standard section cards.
    public static let cardCornerRadius: CGFloat = Radius.card

    /// Spacing between section cards down a tab.
    public static let sectionSpacing: CGFloat = 16

    /// The window behind the cards: a soft grey in light mode, near-black in
    /// dark, so a white card reads as a card without a heavy border.
    public static let windowBackground = color(light: 0xF6F6F8, dark: 0x1E1E22)

    /// The window's sidebar: the WhatX sidebar tint (rgba(236,236,240,.78)
    /// light, rgba(44,44,50,.78) dark) over `windowBackground`, flattened to
    /// one colour. It covers the system sidebar material, which blends in the
    /// desktop behind the window, so it came out a flat grey in light and
    /// much lighter than the content in dark.
    public static let sidebarBackground = color(light: 0xEEEEF2, dark: 0x29292E)

    /// The surface a section card sits on in the window.
    public static let cardSurface = Color(nsColor: dynamicNSColor(
        light: .white,
        dark: NSColor.white.withAlphaComponent(0.05)
    ))

    /// A card on glass (the popover): translucent, so the glass shows through.
    public static let glassCard = Color(nsColor: dynamicNSColor(
        light: NSColor.white.withAlphaComponent(0.72),
        dark: NSColor.white.withAlphaComponent(0.06)
    ))

    /// The card's half-point edge.
    public static let cardBorder = Color(nsColor: dynamicNSColor(
        light: NSColor.black.withAlphaComponent(0.05),
        dark: NSColor.white.withAlphaComponent(0.06)
    ))

    /// Primary text: titles and values. An explicit colour, not
    /// `Color.primary`, which resolves to the system label colour: 85% black
    /// in light mode, and in a vibrant popover blended with what is behind it,
    /// which turned it a washed grey.
    public static let text = color(light: 0x1D1D1F, dark: 0xF5F5F7)

    /// The popover's glass: a near-white (light) or near-black (dark) tint
    /// laid over the system popover material, which on its own reads as flat
    /// mid-grey. On macOS 26 and later the system popover is real glass and
    /// shows more of what is behind it: at the design's .74 the light surface
    /// measured #dddce0 on screen against the design's #f0f3f8, and .94
    /// brings it back. The choice is by running OS, not by linked SDK: a
    /// shipped build links the current SDK, so the two agree; only a plain
    /// `swift build` dev run on 26+ (stamped SDK 14, old look) gets .94 on
    /// the old material and looks too opaque. Earlier systems keep the
    /// design's .74. The dark value is deeper than the design's
    /// rgba(36,36,40,.72) for a separate reason: the popover lightens its
    /// content in dark mode. It was measured on macOS 27 only.
    public static let popoverGlass = Color(nsColor: dynamicNSColor(
        light: NSColor(srgbRed: 246 / 255, green: 246 / 255, blue: 249 / 255, alpha: lightPopoverGlassAlpha),
        dark: NSColor(srgbRed: 25 / 255, green: 25 / 255, blue: 28 / 255, alpha: 0.95)
    ))

    private static var lightPopoverGlassAlpha: CGFloat {
        if #available(macOS 26, *) { return 0.94 }
        return 0.74
    }

    /// Secondary text: labels, captions, the quiet half of a reading.
    public static let text2 = color(light: 0x5C5C63, dark: 0xA8A8B0)

    /// A glyph drawn on a palette fill (a tile icon's circle): white on the
    /// deep light-mode fills, near-black on the bright dark-mode ones, where
    /// white was too faint to read.
    public static let onFill = color(light: 0xFFFFFF, dark: 0x1D1D1F)

    /// Purple from the WhatX palette, for a neutral tile icon (temperature)
    /// that has no status of its own.
    public static let purple = color(light: 0x7A3DB8, dark: 0xCF86F5)

    /// Neutral fill for inset blocks, segmented tracks and quiet buttons.
    public static let fill = Color(nsColor: dynamicNSColor(
        light: NSColor(srgbRed: 120 / 255, green: 120 / 255, blue: 128 / 255, alpha: 0.12),
        dark: NSColor(srgbRed: 118 / 255, green: 118 / 255, blue: 128 / 255, alpha: 0.26)
    ))

    /// The raised pill on the selected option of a segmented control.
    public static let segmentSelection = Color(nsColor: dynamicNSColor(
        light: .white,
        dark: NSColor.white.withAlphaComponent(0.18)
    ))

    /// Selected sidebar row.
    public static let selection = Color(nsColor: dynamicNSColor(
        light: NSColor(srgbRed: 0, green: 122 / 255, blue: 1, alpha: 0.14),
        dark: NSColor(srgbRed: 10 / 255, green: 132 / 255, blue: 1, alpha: 0.30)
    ))

    /// Hairline between rows inside a card.
    public static let separator = Color(nsColor: dynamicNSColor(
        light: NSColor.black.withAlphaComponent(0.08),
        dark: NSColor.white.withAlphaComponent(0.10)
    ))

    /// The three status bands every coloured readout maps into. Keeping the
    /// band, not the colour, as the shared currency means a view can ask for
    /// the right *variant* (vivid for a fill, text-grade for a label) without
    /// each site re-deriving thresholds.
    public enum Status: CaseIterable {
        case good, warning, critical
        /// Informational, not a judgement: an update, a Pro badge.
        case info
    }

    /// Apple's "service recommended" health threshold, in percent. The health
    /// band below and `HealthBar`'s tick both read it, so they cannot disagree.
    public static let serviceThresholdPercent: Double = 80

    /// Battery-health band, keyed to Apple's service thresholds: warning at
    /// "service recommended" (`serviceThresholdPercent`), critical when the
    /// battery is genuinely poor (60%). Every health readout shares this so the
    /// bands never drift.
    public static func healthStatus(_ percent: Double) -> Status {
        switch percent {
        case ..<60: return .critical
        case ..<serviceThresholdPercent: return .warning
        default: return .good
        }
    }

    /// Charge-level band for accessories and live charge: critical when nearly
    /// flat, warning when low, good otherwise.
    public static func levelStatus(_ percent: Int) -> Status {
        switch percent {
        case ..<15: return .critical
        case ..<30: return .warning
        default: return .good
        }
    }

    /// Vivid variant: progress fills, bar tints, capsule backgrounds. NOT for
    /// text on a window background; see `textColor(_:)`.
    public static func color(_ status: Status) -> Color {
        switch status {
        case .good: return .green
        case .warning: return .orange
        case .critical: return .red
        case .info: return .blue
        }
    }

    /// Soft background behind a status tag or a tile icon.
    public static func tint(_ status: Status) -> Color {
        switch status {
        case .good: return tint(light: (52, 199, 89, 0.16), dark: (48, 209, 88, 0.18))
        case .warning: return tint(light: (255, 149, 0, 0.18), dark: (255, 159, 10, 0.20))
        case .critical: return tint(light: (255, 59, 48, 0.14), dark: (255, 69, 58, 0.20))
        case .info: return tint(light: (0, 122, 255, 0.13), dark: (10, 132, 255, 0.22))
        }
    }

    /// Text-grade variant: dark enough to read as running text. The vivid
    /// system colours are roughly 2:1 against a light window (well under the
    /// 4.5:1 minimum), so light mode uses the WhatX palette's deeper shades;
    /// dark mode uses its brighter ones, which pass on the dark background.
    public static func textColor(_ status: Status) -> Color {
        switch status {
        case .good: return color(light: 0x1C7D36, dark: 0x3DDC63)
        case .warning: return color(light: 0xB55A00, dark: 0xFFA53A)
        case .critical: return color(light: 0xC4251B, dark: 0xFF6961)
        case .info: return color(light: 0x0A63C9, dark: 0x5AA9FF)
        }
    }

    /// The vivid health colour for a percentage (fills and tints).
    public static func health(_ percent: Double) -> Color {
        color(healthStatus(percent))
    }

    /// The vivid charge-level colour for a percentage (fills and tints).
    public static func level(_ percent: Int) -> Color {
        color(levelStatus(percent))
    }

    /// Text-grade health colour for a percentage.
    public static func healthText(_ percent: Double) -> Color {
        textColor(healthStatus(percent))
    }

    /// Text-grade charge-level colour for a percentage.
    public static func levelText(_ percent: Int) -> Color {
        textColor(levelStatus(percent))
    }

    /// A colour that switches between a light and a dark value with the
    /// system appearance.
    public static func dynamicNSColor(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }

    static func color(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: dynamicNSColor(light: nsColor(hex: light), dark: nsColor(hex: dark)))
    }

    static func tint(light: (Int, Int, Int, Double), dark: (Int, Int, Int, Double)) -> Color {
        func make(_ c: (Int, Int, Int, Double)) -> NSColor {
            NSColor(srgbRed: CGFloat(c.0) / 255, green: CGFloat(c.1) / 255, blue: CGFloat(c.2) / 255, alpha: CGFloat(c.3))
        }
        return Color(nsColor: dynamicNSColor(light: make(light), dark: make(dark)))
    }

    private static func nsColor(hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
