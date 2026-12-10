import SwiftUI

/// The small "PRO" mark beside a Pro feature's name. Shown to free users too,
/// so they can see what Pro adds.
public struct ProBadge: View {
    public init() {}

    public var body: some View {
        Text("PRO")
            .scaledFont(token: .badge)
            .tracking(0.4)
            .foregroundStyle(Theme.textColor(.info))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(Theme.tint(.info), in: RoundedRectangle(cornerRadius: Theme.Radius.badge, style: .continuous))
            .accessibilityLabel("Pro feature")
    }
}
