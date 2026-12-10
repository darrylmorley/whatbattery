import SwiftUI

/// One reading: a quiet label with the value under it.
///
/// The window used to list these as label-then-value rows pinned to the left
/// margin, which left most of a 760pt window empty and made eight readings a
/// column of text to scan top to bottom. Stacked tiles flow across the width
/// instead, and putting the value on its own line lets it carry weight without
/// fighting the label.
///
/// Plain tiles sit straight on a card (`MetricGrid`). `filled` tiles have their
/// own soft fill and go in a `FillTileGrid`; their label stays on one
/// line, their value may wrap.
public struct MetricTile<Value: View>: View {
    private let label: String
    private let filled: Bool
    private let value: Value

    /// `filled` puts the tile on its own soft fill, for a fixed
    /// grid of readings (`FillTileGrid`); plain tiles sit straight on a card.
    public init(_ label: String, filled: Bool = false, @ViewBuilder value: () -> Value) {
        self.label = label
        self.filled = filled
        self.value = value()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(alignment: .leading, spacing: filled ? 4 : 2) {
            Text(label)
                .textCase(.uppercase)
                .scaledFont(token: .caption)
                .tracking(filled ? 0.4 : 0.2)
                .foregroundStyle(Theme.text2)
                .lineLimit(filled ? 1 : nil)
                .minimumScaleFactor(filled ? 0.8 : 1)
            value
        }
        .padding(.horizontal, filled ? 12 : 0)
        .padding(.vertical, filled ? 11 : 0)
        .frame(maxWidth: .infinity, maxHeight: filled ? .infinity : nil, alignment: filled ? .topLeading : .leading)
        // Fill only: on a white card the fill is the edge, and an outline
        // on top read as a box around every reading.
        .background {
            if filled { shape.fill(Theme.fill) }
        }
    }
}

/// The bold reading in a filled tile, always at the `value` type token: one
/// line if it fits, else as many as it needs, so it is never cut off.
/// `FillTileGrid` gives every tile in a row the tallest tile's height. It used to drop a fifth smaller first, which
/// left "96W charger" visibly smaller than "13.18 V" in the next tile.
public struct MetricTileValue: View {
    private let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .scaledFont(token: .value)
            .tracking(Theme.tightTracking)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Filled reading tiles in equal columns: four across, so eight readings make
/// two even rows, dropping to two across when the space is too narrow for a
/// value like "100%, fully charged" to fit a quarter of it. Every tile in a
/// row takes the row's height, so the fills line up.
///
/// A `Layout` rather than a measured width in state: the column count comes
/// from the width actually proposed, so there is no first frame at the wrong
/// count and no feedback loop near the threshold.
public struct FillTileGrid: Layout {
    private let spacing: CGFloat = 8

    /// Below this, a quarter-width tile is narrower than its longest values.
    /// The main window at its 840 pt minimum, with the sidebar at its 190 pt
    /// minimum and a scroll bar showing, gives the grid 541 pt, which still
    /// gets four columns.
    private static var fourColumnMinWidth: CGFloat { 520 }

    public init() {}

    /// An unbounded proposal (`.infinity`) counts as no width at all.
    private func finite(_ width: CGFloat?) -> CGFloat? {
        width.flatMap { $0.isFinite ? $0 : nil }
    }

    private func columns(for width: CGFloat?) -> Int {
        guard let width = finite(width) else { return 4 }
        return width >= Self.fourColumnMinWidth ? 4 : 2
    }

    private func rows(_ subviews: Subviews, width: CGFloat?) -> (columnWidth: CGFloat?, heights: [CGFloat]) {
        let count = columns(for: width)
        let columnWidth = finite(width).map { max(0, ($0 - spacing * CGFloat(count - 1)) / CGFloat(count)) }
        var heights: [CGFloat] = []
        var index = 0
        while index < subviews.count {
            let row = subviews[index..<min(index + count, subviews.count)]
            heights.append(row.map { $0.sizeThatFits(ProposedViewSize(width: columnWidth, height: nil)).height }.max() ?? 0)
            index += count
        }
        return (columnWidth, heights)
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let layout = rows(subviews, width: proposal.width)
        let height = layout.heights.reduce(0, +) + spacing * CGFloat(max(layout.heights.count - 1, 0))
        let width = finite(proposal.width) ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max().map { $0 * 4 + spacing * 3 } ?? 0
        return CGSize(width: width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let count = columns(for: bounds.width)
        let layout = rows(subviews, width: bounds.width)
        let columnWidth = layout.columnWidth ?? 0
        var y = bounds.minY
        for (rowIndex, rowHeight) in layout.heights.enumerated() {
            for column in 0..<count {
                let index = rowIndex * count + column
                guard index < subviews.count else { break }
                let x = bounds.minX + CGFloat(column) * (columnWidth + spacing)
                subviews[index].place(
                    at: CGPoint(x: x, y: y),
                    proposal: ProposedViewSize(width: columnWidth, height: rowHeight)
                )
            }
            y += rowHeight + spacing
        }
    }
}

public extension MetricTile where Value == Text {
    /// The common case: a plain string reading.
    init(_ label: String, _ value: String, filled: Bool = false) {
        self.init(label, filled: filled) {
            Text(value)
        }
    }
}

/// Tiles laid out across the available width, wrapping as the window narrows.
/// `minimum` is per column, so a wider window gets more columns rather than
/// wider ones.
public struct MetricGrid<Content: View>: View {
    private let minimum: CGFloat
    private let content: Content

    public init(minimum: CGFloat = 150, @ViewBuilder content: () -> Content) {
        self.minimum = minimum
        self.content = content()
    }

    public var body: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: minimum), spacing: 20, alignment: .leading)],
            alignment: .leading,
            spacing: 14
        ) {
            content
        }
    }
}
