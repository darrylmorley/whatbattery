import SwiftUI

/// One reading in the popover's two-column grid: a coloured round icon, a quiet
/// title, the value, and an optional line under it. The WhatX glance tile, the
/// same shape WhatCable's popover uses for a port.
public struct GlanceTile<Accessory: View>: View {
    private let title: String
    private let value: String
    private let detail: String?
    private let systemImage: String
    private let iconColor: Color
    private let isIdle: Bool
    private let accessory: Accessory
    @Environment(\.fontScale) private var fontScale

    /// Tall enough that a tile with a detail line and one without line up in
    /// the same row.
    public static var minHeight: CGFloat { 112 }

    public init(
        _ title: String,
        value: String,
        detail: String? = nil,
        systemImage: String,
        iconColor: Color,
        isIdle: Bool = false,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.value = value
        self.detail = detail
        self.systemImage = systemImage
        self.iconColor = iconColor
        self.isIdle = isIdle
        self.accessory = accessory()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(isIdle ? Theme.text2 : Theme.onFill)
                .frame(width: 34, height: 34)
                .background(isIdle ? Theme.fill : iconColor, in: .circle)
                .accessibilityHidden(true)
            // The readings start a fixed 10 pt under the icon and any spare
            // height goes below them, so titles and values line up across a
            // row however many lines each tile carries.
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .scaledFont(token: .detail)
                    .foregroundStyle(Theme.text2)
                    // SwiftUI's line box for this size is a point taller than
                    // the design's (at 100% text); pull the value up to sit
                    // where it does.
                    .padding(.bottom, -CGFloat(fontScale))
                Text(value)
                    .scaledFont(token: .value, weight: isIdle ? .regular : nil)
                    .tracking(Theme.tightTracking)
                    .foregroundStyle(isIdle ? Theme.text2 : Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let detail {
                    // One line, shrinking a little before it truncates: a
                    // second line made its tile, and so its row, taller than
                    // the rest ("5,951 mAh of 6,249 mAh" at 100% text).
                    Text(detail)
                        .scaledFont(token: .detail)
                        .monospacedDigit()
                        .foregroundStyle(Theme.text2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        // The whole line, if it was cut short.
                        .help(detail)
                }
                accessory
            }
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, minHeight: Self.minHeight, maxHeight: .infinity, alignment: .topLeading)
        .background {
            // Idle: no surface at all, only an outline, so an absent reading
            // recedes instead of sitting in a card like a real one.
            if !isIdle { shape.fill(Theme.glassCard) }
        }
        .overlay {
            if isIdle {
                shape.strokeBorder(Theme.separator, lineWidth: 1)
            } else {
                shape.strokeBorder(Theme.cardBorder, lineWidth: 0.5)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

public extension GlanceTile where Accessory == EmptyView {
    init(_ title: String, value: String, detail: String? = nil, systemImage: String, iconColor: Color, isIdle: Bool = false) {
        self.init(title, value: value, detail: detail, systemImage: systemImage, iconColor: iconColor, isIdle: isIdle) { EmptyView() }
    }
}

/// A translucent card for a group of rows on the popover's glass.
public struct GlassCard: ViewModifier {
    private let padding: CGFloat

    public init(padding: CGFloat = 14) {
        self.padding = padding
    }

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.glassCard, in: RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
                    .strokeBorder(Theme.cardBorder, lineWidth: 0.5)
            )
    }
}

public extension View {
    /// `padding` 0 is for a card of hairline-separated rows, which pad
    /// themselves.
    func glassCard(padding: CGFloat = 14) -> some View {
        modifier(GlassCard(padding: padding))
    }
}
