import SwiftUI

/// The WhatX press and hover feel for rows and tappable cards: a fill that
/// fades in on hover over 0.18 s, and a slight shrink to 0.98 while pressed.
/// With Reduce Motion on, the fill appears at once and nothing scales.
public struct HoverPressStyle: ButtonStyle {
    private let cornerRadius: CGFloat
    private let scalesOnPress: Bool

    public init(cornerRadius: CGFloat, scalesOnPress: Bool = true) {
        self.cornerRadius = cornerRadius
        self.scalesOnPress = scalesOnPress
    }

    public func makeBody(configuration: Configuration) -> some View {
        HoverPressBody(configuration: configuration, cornerRadius: cornerRadius, scalesOnPress: scalesOnPress)
    }
}

private struct HoverPressBody: View {
    let configuration: ButtonStyle.Configuration
    let cornerRadius: CGFloat
    let scalesOnPress: Bool
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    /// A disabled button gets no hover or press feedback, so it never looks
    /// clickable.
    private var lit: Bool { isEnabled && (hovering || configuration.isPressed) }
    private var pressed: Bool { isEnabled && configuration.isPressed }

    var body: some View {
        configuration.label
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.fill)
                    .opacity(lit ? 1 : 0)
            )
            .scaleEffect(scalesOnPress && pressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: Theme.Motion.hover), value: hovering)
            .animation(reduceMotion ? nil : .easeOut(duration: Theme.Motion.hover), value: configuration.isPressed)
            .onHover { hovering = $0 }
    }
}
