import SwiftUI
import WhatBatteryAppKit

/// The locked-feature upsell shown in place of a Pro section in the free build.
/// One parameterised card for every gate (history, accessories, iDevice, etc.)
/// so they stay visually identical and a copy tweak lands once.
struct UpsellCard: View {
    let title: String
    let systemImage: String
    let message: String

    private static let storeURL = URL(string: "https://www.whatbattery.app")!

    var body: some View {
        SectionCard {
            content
        }
    }

    /// One row: the gate's icon on a tinted tile, the pitch, and the button
    /// at the end, so the card reads as one offer rather than a stack.
    private var content: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: systemImage)
                .scaledFont(size: 16, weight: .semibold)
                .foregroundStyle(Theme.textColor(.info))
                .frame(width: 36, height: 36)
                .background(Theme.tint(.info), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(title)
                        .scaledFont(token: .heading)
                        .tracking(Theme.tightTracking)
                    ProBadge()
                }
                Text(message)
                    .scaledFont(token: .body)
                    .foregroundStyle(Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Already have a key? Add it in Settings.")
                    .scaledFont(token: .small)
                    .foregroundStyle(Theme.text2)
                    .padding(.top, 3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Link(destination: Self.storeURL) {
                Text("Get WhatBattery Pro")
                    .scaledFont(token: .body, weight: .semibold)
                    .foregroundStyle(Theme.onFill)
                    .padding(.horizontal, 16)
                    .frame(height: 30)
                    .background(Theme.textColor(.info), in: .capsule)
                    .fixedSize()
            }
            .buttonStyle(.plain)
        }
    }
}
