import SwiftUI
import AppKit
import WhatBatteryCore
import WhatBatteryAppKit

/// The in-app "update available" banner, shown at the top of the main window's
/// This Mac tab. Tracks the installer's live state through download, verify, and
/// install. Free feature.
struct UpdateBanner: View {
    let update: AvailableUpdate
    @ObservedObject private var installer = Installer.shared

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .scaledFont(.title3)
                .foregroundStyle(Theme.textColor(.info))
            VStack(alignment: .leading, spacing: 2) {
                Text(AppInfo.updateAvailableTitle(update.version))
                    .scaledFont(token: .heading)
                statusLine
                    .scaledFont(token: .small)
                    .foregroundStyle(Theme.text2)
            }
            Spacer()
            actionButtons
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        // A fixed informational blue, not Color.accentColor: the accent follows
        // the user's system colour, so a red or graphite accent made this
        // "there's a new version" banner read as an alert.
        .background(Theme.tint(.info), in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    @ViewBuilder
    private var statusLine: some View {
        switch installer.state {
        case .idle:
            Text("You're on \(AppInfo.version)")
        case .downloading:
            Text("Downloading…")
        case .verifying:
            Text("Verifying Signature…")
        case .installing:
            Text("Installing, WhatBattery will relaunch")
        case .failed(let message):
            Text("Install failed: \(message)").foregroundStyle(Theme.textColor(.critical))
        case .blocked(let message):
            Text(message).foregroundStyle(Theme.textColor(.warning))
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        switch installer.state {
        case .idle, .failed:
            HStack(spacing: 6) {
                Button("View Release") {
                    NSWorkspace.shared.open(update.url)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                if update.downloadURL != nil {
                    Button("Install Update") {
                        Installer.shared.install(update)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
        case .blocked:
            // Self-update can't run here; only offer the manual download path.
            Button("View Release") {
                NSWorkspace.shared.open(update.url)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        case .downloading, .verifying, .installing:
            ProgressView().controlSize(.small)
        }
    }
}
