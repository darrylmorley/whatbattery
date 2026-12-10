import SwiftUI

/// The battery-health bar, shared by the popover, the main window Overview and
/// the iDevice card so they cannot drift apart.
///
/// A plain linear `ProgressView` made 99.6% and 82% look nearly identical, so
/// the bar carries a tick at Apple's 80% service threshold: the number now has
/// a reference point at a glance. The tick stands taller than the track, so it
/// reads against both the filled and unfilled portion no matter where the fill
/// ends.
public struct HealthBar: View {
    private let percent: Double

    /// Apple's "service recommended" threshold as a fraction of the bar, from
    /// the same constant `Theme.healthStatus` uses.
    private static let serviceThreshold = Theme.serviceThresholdPercent / 100

    private static let thresholdText = "\(Int((serviceThreshold * 100).rounded()))%"

    private static let tickWidth: CGFloat = 1.5

    private let compact: Bool
    private let trackHeight: CGFloat
    private let tickHeight: CGFloat

    /// `compact` is the slimmer 4 pt bar that fits inside a popover tile. It
    /// takes only the track's height (the tick stands out above and below
    /// it) and has no caption, so it adds as little as possible to the tile.
    public init(percent: Double, compact: Bool = false) {
        self.percent = percent
        self.compact = compact
        self.trackHeight = compact ? 4 : 6
        self.tickHeight = compact ? 10 : 12
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            bar
            // The tick used to be explained only by a hover tooltip, so most
            // people saw an unlabelled mark. The caption sits centred under it.
            if !compact {
                TickLabelLayout(fraction: Self.serviceThreshold) {
                    Text(Self.thresholdText)
                        .scaledFont(token: .small)
                        .foregroundStyle(Theme.text2)
                        .monospacedDigit()
                }
            }
        }
        .help("The mark is \(Self.thresholdText), Apple's service threshold.")
        .accessibilityElement()
        .accessibilityLabel("Battery Health")
        .accessibilityValue("\(Int(percent.rounded())) percent")
    }

    private var bar: some View {
        GeometryReader { geo in
            let fraction = min(max(percent, 0), 100) / 100
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.fill)
                    .frame(height: trackHeight)
                // The floor keeps a sliver of fill visible at very low health,
                // but only above zero: a 0% battery must render an empty track,
                // not the same blob a 2% one gets.
                if fraction > 0 {
                    Capsule()
                        .fill(Theme.health(percent))
                        .frame(width: max(trackHeight, geo.size.width * fraction), height: trackHeight)
                }
                Rectangle()
                    .fill(.secondary)
                    .frame(width: Self.tickWidth, height: tickHeight)
                    .offset(x: geo.size.width * Self.serviceThreshold - Self.tickWidth / 2)
            }
            .frame(height: tickHeight)
        }
        .frame(height: tickHeight)
        // Compact: lay out at the track's height and let the tick overhang.
        .frame(height: compact ? trackHeight : tickHeight)
    }
}

/// Places its single subview centred on `fraction` of the proposed width,
/// clamped so it never runs past either edge.
private struct TickLabelLayout: Layout {
    let fraction: Double

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        return CGSize(width: proposal.width ?? size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let label = subviews.first else { return }
        let size = label.sizeThatFits(.unspecified)
        let centred = bounds.minX + bounds.width * fraction - size.width / 2
        let x = min(max(centred, bounds.minX), bounds.maxX - size.width)
        label.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(size))
    }
}
