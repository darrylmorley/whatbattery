import SwiftUI

public extension View {
    /// A fixed sidebar column with no show/hide toggle in the title bar.
    ///
    /// The order matters: `.toolbar(removing:)` applied after the column
    /// width resets the sidebar to AppKit's default 140 pt minimum, so the
    /// window opened with a 144 pt sidebar that truncated "This Mac". The
    /// width has to be the outer modifier.
    func sidebarColumn(min: CGFloat, ideal: CGFloat, max: CGFloat) -> some View {
        toolbar(removing: .sidebarToggle)
            .navigationSplitViewColumnWidth(min: min, ideal: ideal, max: max)
    }
}
