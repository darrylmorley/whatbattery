import SwiftUI

/// A small coloured status tag, e.g. "Underpowered charger" or "Wearing
/// faster than usual". One definition so every tag matches, here and in the
/// other WhatX apps.
///
/// The capsule uses the soft band tint; the text uses the text-grade colour,
/// because the vivid system colours are roughly 2:1 as text on a light window
/// and unreadable at this size.
public struct StatusPill: View {
    private let text: String
    private let status: Theme.Status
    private let systemImage: String?

    public init(_ text: String, status: Theme.Status = .warning, systemImage: String? = nil) {
        self.text = text
        self.status = status
        self.systemImage = systemImage
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
                    .scaledFont(size: 10, weight: .bold)
            }
            Text(text)
                .scaledFont(token: .small, weight: .semibold)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .frame(height: 22)
        .background(Theme.tint(status), in: .capsule)
        .foregroundStyle(Theme.textColor(status))
        .accessibilityElement(children: .combine)
    }
}
