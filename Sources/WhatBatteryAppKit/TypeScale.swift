import SwiftUI

/// The WhatX family type scale. Every app has these ten tokens with the same
/// names, sizes and weights. Sizes are points on screen at 100% text; the
/// user's text scale multiplies them (`.scaledFont(token:)`).
public enum TypeToken: CaseIterable, Sendable {
    /// The one big number on a page.
    case hero
    /// About, welcome, licence, upgrade and Pro overview screen titles.
    case largeTitle
    /// App name in the header, window page title, a card's headline.
    case title
    /// Tile values, key numbers, stat values.
    case value
    /// Rows, row labels and values, list cells, footer rows, settings rows.
    case body
    /// Card titles, section titles, empty-state titles.
    case heading
    /// Header subtitle, the line under a value, tile labels, version, button labels.
    case detail
    /// Hints, notes, captions, timestamps, pill text, sub-group headings.
    case small
    /// Uppercase tracked labels (CAPACITY, CONDITION).
    case caption
    /// PRO.
    case badge

    public var size: Double {
        switch self {
        case .hero: return 44
        case .largeTitle: return 17
        case .title: return 15
        case .value: return 14
        case .body: return 13
        case .heading: return 13
        case .detail: return 12
        case .small: return 11
        case .caption: return 10.5
        case .badge: return 9.5
        }
    }

    public var weight: Font.Weight {
        switch self {
        case .hero, .badge: return .bold
        case .largeTitle, .title, .value, .heading, .caption: return .semibold
        case .body, .detail, .small: return .regular
        }
    }

    /// Only values line their digits up.
    public var monospacedDigit: Bool { self == .value }
}

public extension View {
    /// A family type token at the user's text scale. `weight` is for the few
    /// roles the scale allows to differ: a value with no reading (regular), a
    /// row value (medium), a capsule button (medium), a pill (semibold).
    /// `design` is for monospaced identifiers (a serial number).
    func scaledFont(token: TypeToken, weight: Font.Weight? = nil, design: Font.Design? = nil) -> some View {
        modifier(ScaledFontModifier(size: token.size, design: design, weight: weight ?? token.weight, monospacedDigit: token.monospacedDigit))
    }
}
