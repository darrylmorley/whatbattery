import SwiftUI

/// Renders `BluetoothAccessNotice` for the shared permission: a card for the
/// Accessories tab, or a compact line under the readout toggle in Settings.
/// Renders nothing when access is granted.
public struct BluetoothAccessNoticeView: View {
    public enum Layout { case card, compact }

    @ObservedObject private var permission = BluetoothPermission.shared
    @Environment(\.openURL) private var openURL
    private let layout: Layout

    public init(layout: Layout) {
        self.layout = layout
    }

    public var body: some View {
        let notice = BluetoothAccessNotice(permission.authorization)
        Group {
            if let message = notice.message {
                switch layout {
                case .card:
                    SectionCard("Bluetooth access", systemImage: icon(notice)) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(message)
                                .scaledFont(token: .body)
                                .fixedSize(horizontal: false, vertical: true)
                            buttons(notice)
                        }
                    }
                case .compact:
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: icon(notice))
                            .foregroundStyle(Theme.textColor(.info))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(message)
                                .scaledFont(token: .small)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            buttons(notice)
                        }
                    }
                }
            }
        }
        .onAppear { permission.refresh() }
    }

    @ViewBuilder
    private func buttons(_ notice: BluetoothAccessNotice) -> some View {
        if notice.showsAllowButton {
            Button(BluetoothAccessNotice.allowButtonTitle) { permission.request() }
        }
        if notice.showsSettingsButton {
            Button(BluetoothAccessNotice.settingsButtonTitle) {
                openURL(BluetoothAccessNotice.settingsURL)
            }
        }
    }

    private func icon(_ notice: BluetoothAccessNotice) -> String {
        switch notice {
        case .denied: return "exclamationmark.triangle"
        case .restricted: return "lock"
        default: return "dot.radiowaves.left.and.right"
        }
    }
}
