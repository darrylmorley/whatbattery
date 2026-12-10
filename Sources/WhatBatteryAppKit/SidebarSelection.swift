import SwiftUI
import AppKit

public extension View {
    /// Swaps the sidebar's solid accent selection for the WhatX soft tint.
    ///
    /// SwiftUI has no setting for the colour of a `List` selection on macOS:
    /// the table underneath draws it, in the accent colour with white text,
    /// and `.tint` does not reach it. This switches that drawing off on the
    /// table itself, so the `List` keeps its selection, arrow keys and
    /// VoiceOver state, and each row draws `sidebarSelectionBackground`.
    func softSidebarSelection() -> some View {
        background(SidebarHighlightRemover())
    }

    /// The selected row's soft tint, for a row in a `softSidebarSelection` list.
    func sidebarSelectionBackground(_ isSelected: Bool) -> some View {
        listRowBackground(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? Theme.selection : .clear)
                .padding(.horizontal, 10)
        )
    }
}

/// Finds the table that backs the sibling `List` and turns its selection
/// highlight off. SwiftUI builds the table on its own schedule and may
/// rebuild it, so while this view's window is visible it checks once a
/// second that the table it holds is still the List's, and looks again if
/// not. The check stops while the window is not visible (closed but kept,
/// miniaturised, on another Space or fully covered), so a hidden window
/// does not wake the Mac.
///
/// For a `List` in a `NavigationSplitView` column: the search stops at the
/// split view, so a table in another column is never touched.
private struct SidebarHighlightRemover: NSViewRepresentable {
    func makeNSView(context: Context) -> SidebarHighlightRemoverView { SidebarHighlightRemoverView() }

    func updateNSView(_ view: SidebarHighlightRemoverView, context: Context) {
        view.ensure()
    }
}

/// The view behind `softSidebarSelection`. Internal so tests can watch it.
final class SidebarHighlightRemoverView: NSView {
    private var timer: Timer?
    /// How many times the watcher has fired, for tests.
    private(set) var watcherFires = 0

    private var occlusionObserver: NSObjectProtocol?

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        stopWatching()
        if let occlusionObserver {
            NotificationCenter.default.removeObserver(occlusionObserver)
            self.occlusionObserver = nil
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let window else {
            stopWatching()
            return
        }
        // Occlusion rather than close or miniaturise notifications: it is the
        // one signal that covers every way the window stops being seen,
        // including orderOut, which posts nothing else.
        occlusionObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification,
            object: window,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateWatching() }
        }
        // Deferred: SwiftUI adds the List's table after this view, and the
        // window may only report itself visible once it is ordered in.
        DispatchQueue.main.async { [weak self] in
            self?.ensure()
            self?.updateWatching()
        }
        updateWatching()
    }

    /// Runs the watcher while the window is visible and stops it otherwise.
    /// Coming back into view checks at once, rather than a second later.
    private func updateWatching() {
        guard let window, window.occlusionState.contains(.visible) else {
            stopWatching()
            return
        }
        guard timer == nil else { return }
        ensure()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.watcherFires += 1
                self?.ensure()
            }
        }
    }

    private func stopWatching() {
        timer?.invalidate()
        timer = nil
    }

    /// Finds the List's current table, if built, and keeps its
    /// highlight off. A walk of the sidebar column's few views.
    func ensure() {
        guard window != nil, let table = listTable() else { return }
        if table.selectionHighlightStyle != .none {
            table.selectionHighlightStyle = .none
        }
    }

    /// The nearest table above this view (the List's background, so a
    /// sibling of the List's own table), searched no higher than the
    /// split view. Above that sits the detail pane, whose tables are not
    /// ours: if the List's table is not built yet, this finds nothing and
    /// the search tries again, rather than taking a detail table.
    /// Outside a split view there is no such bound, so it finds nothing
    /// rather than risk another List's table.
    private func listTable() -> NSTableView? {
        var node = superview
        var found: NSTableView?
        while let current = node, !(current is NSSplitView) {
            if found == nil { found = Self.tables(in: current).first }
            node = current.superview
        }
        return node is NSSplitView ? found : nil
    }

    private static func tables(in view: NSView) -> [NSTableView] {
        if let table = view as? NSTableView { return [table] }
        return view.subviews.flatMap(tables)
    }
}
