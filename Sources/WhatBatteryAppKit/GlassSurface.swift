import SwiftUI

/// The one place a glass surface is drawn: Liquid Glass on macOS 26 and later,
/// the frosted `.regularMaterial` on 14 and 15, which have no `glassEffect`.
/// Keeping the only `glassEffect` call here keeps the availability check in
/// one place. Same modifier as WhatCable's, so the two apps match.
public struct GlassSurface: ViewModifier {
    @Environment(\.forceMaterialSurfaces) private var forceMaterial
    let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat) {
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26, *), !forceMaterial {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
        }
    }
}

/// Forces the material fallback, for previews of the macOS 14/15 look.
public struct ForceMaterialSurfacesKey: EnvironmentKey {
    public static let defaultValue = false
}

public extension EnvironmentValues {
    var forceMaterialSurfaces: Bool {
        get { self[ForceMaterialSurfacesKey.self] }
        set { self[ForceMaterialSurfacesKey.self] = newValue }
    }
}

public extension View {
    func glassSurface(cornerRadius: CGFloat = Theme.Radius.surface) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius))
    }
}
