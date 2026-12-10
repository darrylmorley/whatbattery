import SwiftUI

/// The `.task(id:)` key behind `.pollWhileVisible`. The extra id is dropped
/// while hidden, so changing it on a hidden tab does not restart the task
/// (and does not run `onPause` again).
public struct PollTaskKey<ID: Equatable>: Equatable {
    let visible: Bool
    let id: ID?
    public init(visible: Bool, id: ID) {
        self.visible = visible
        self.id = visible ? id : nil
    }
}

public enum PollSchedule {
    /// One task start for one key. Hidden: run `onPause` and stop. Visible:
    /// run the action at once, then once per interval until cancelled.
    /// `sleep` is injected so tests drive it without real time. Main actor,
    /// as the `.task` closure it replaces was: `onPause` and `action` write
    /// view state.
    @MainActor
    public static func run(
        visible: Bool,
        every interval: Duration,
        sleep: (Duration) async throws -> Void,
        onPause: (@MainActor () -> Void)?,
        action: @MainActor () async -> Void
    ) async {
        guard visible else { onPause?(); return }
        while !Task.isCancelled {
            await action()
            do { try await sleep(interval) } catch { return }
        }
    }
}

extension View {
    /// Runs `action` at once and then every `interval` while this view's tab
    /// is frontmost (`hostTabActive`), and stops when it is not or when the
    /// view disappears. A change of `id` while visible restarts at once.
    public func pollWhileVisible<ID: Equatable>(
        every interval: Duration,
        id: ID = 0,
        onPause: (@MainActor () -> Void)? = nil,
        action: @escaping @MainActor () async -> Void
    ) -> some View {
        modifier(PollWhileVisibleModifier(interval: interval, id: id, onPause: onPause, action: action))
    }
}

struct PollWhileVisibleModifier<ID: Equatable>: ViewModifier {
    @Environment(\.hostTabActive) private var isActive
    let interval: Duration
    let id: ID
    let onPause: (@MainActor () -> Void)?
    let action: @MainActor () async -> Void

    func body(content: Content) -> some View {
        content.task(id: PollTaskKey(visible: isActive, id: id)) {
            await PollSchedule.run(
                visible: isActive,
                every: interval,
                sleep: { try await Task.sleep(for: $0) },
                onPause: onPause,
                action: action
            )
        }
    }
}
