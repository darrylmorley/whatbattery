import SwiftUI
import AppKit
import WhatBatteryCore
import WhatBatteryAppKit

/// The dropdown shown when the menu bar icon is clicked.
struct MenuContentView: View {
    @ObservedObject var monitor: BatteryMonitor
    /// Height available on the display the popover will actually appear on,
    /// passed in by the delegate from the status item's own window. Cannot be
    /// derived here: `NSScreen.main` is the focused display, which on a
    /// multi-monitor Mac is often not the one holding the menu bar item, so
    /// deriving it locally could size the popover for a taller screen than the
    /// one it opens on. Nil falls back to `NSScreen.main`.
    var availableHeight: CGFloat?
    @ObservedObject private var proStatus = PluginRegistry.shared.proStatus
    @ObservedObject private var updates = UpdateChecker.shared
    @AppStorage("temperatureUnit") private var temperatureUnit = "C"
    @AppStorage(FontScale.key) private var fontScale = FontScale.defaultValue
    @AppStorage(Self.solidBackgroundKey) private var solidBackground = false
    // Which pane the popover shows. Settings opens here as a pane rather than a
    // separate window. Reset to the main pane whenever the popover closes.
    @State private var pane: Pane = Self.initialPane
    // The main pane's own height with nothing stretched, measured from a hidden
    // copy (see `body`). Nil until the first layout.
    @State private var naturalHeight: CGFloat?

    private enum Pane { case main, settings }

    private static var initialPane: Pane {
        #if DEBUG
        if DebugLaunch.popoverSettings { return .settings }
        #endif
        return .main
    }

    private var tempUnit: BatteryFormatter.TemperatureUnit {
        temperatureUnit == "F" ? .fahrenheit : .celsius
    }

    var body: some View {
        Group {
            switch pane {
            case .main: mainPane
            case .settings: settingsPane
            }
        }
        // A hidden copy of the main pane at its natural height, with the
        // accessory list unscrolled. Measuring this, rather than estimating row
        // heights, is what stops the popover leaving a blank gap above the
        // footer when a row is absent (no time estimate when full or on AC).
        .background(alignment: .top) {
            mainPaneContent(scrollsAccessories: false)
                .fixedSize(horizontal: false, vertical: true)
                .hidden()
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { naturalHeight = $0 }
        }
        .padding(Self.panePadding)
        // One fixed size for both panes so switching to Settings doesn't resize
        // the popover (NSPopover doesn't animate intrinsic SwiftUI size changes).
        // The height follows the main pane's content; Settings fits itself to it.
        .frame(width: popoverWidth, height: popoverHeight)
        // Opt-in solid background, as in WhatCable. The popover's default
        // backdrop is translucent and picks up the desktop behind it, which
        // some people dislike. This paints the colour a normal window uses.
        // It covers the content area only: AppKit draws the arrow outside it,
        // so the arrow stays translucent. Off by default.
        .background {
            if solidBackground {
                Color(nsColor: .windowBackgroundColor)
                    .ignoresSafeArea()
            } else {
                Theme.popoverGlass
                    .ignoresSafeArea()
            }
        }
        .foregroundStyle(Theme.text)
        .environment(\.fontScale, FontScale.clamp(fontScale))
    }

    /// Sized to the main pane's measured content, and capped so a long
    /// accessory list scrolls instead of running off-screen. The Settings form
    /// fits itself to whatever height this gives (see `settingsPane`).
    private static let popoverMaxHeight: CGFloat = 640
    private static let popoverBaseWidth: CGFloat = 360
    /// Inset on every side of both panes. The measured height excludes it.
    private static let panePadding: CGFloat = 12
    /// Used only before the first measurement lands.
    private static let fallbackHeight: CGFloat = 330

    /// Every popover dimension is measured at 100% text and multiplied by the
    /// user's font scale. The frame used to be fixed while the slider went to
    /// 140%, so large-text users got clipped content and truncated values in a
    /// popover that never grew to hold them.
    private var scale: CGFloat { CGFloat(FontScale.clamp(fontScale)) }

    private var popoverWidth: CGFloat { Self.popoverBaseWidth * scale }

    private var popoverHeight: CGFloat {
        // `naturalHeight` is measured at the current text size, so only the cap
        // and the fallback need scaling.
        let content = naturalHeight.map { $0 + Self.panePadding * 2 } ?? Self.fallbackHeight * scale
        let wanted = min(Self.popoverMaxHeight * scale, content)
        // The height cap is measured at 100% text, so scaling it lets a full
        // accessory list at 140% ask for 896pt, which overflows a short display.
        // The screen gets the final say. Losing height is safe rather than
        // clipping: the accessory list is the only flexible row in `mainPane`,
        // so a shorter frame shrinks its ScrollView and the battery header and
        // footer stay put.
        guard let visible = availableHeight ?? NSScreen.main?.visibleFrame.height else { return wanted }
        // No floor above the ceiling: an earlier `max(330, ...)` here re-created
        // the very overflow it was guarding against, since 330 is unscaled and
        // beats `visible - 24` on any display shorter than 354pt. The screen
        // bound always wins; `max(0,)` only stops a negative.
        return min(wanted, max(0, visible - 24))
    }

    // MARK: - Panes

    private var mainPane: some View {
        mainPaneContent(scrollsAccessories: true)
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// `scrollsAccessories: false` lays the accessory list out in full, for the
    /// hidden copy that measures the pane's natural height.
    private func mainPaneContent(scrollsAccessories: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            titleBar

            // Same freshness-bounded fallback as the window's overview, and the
            // desktop branch gates on the latched hasBattery, not on a nil
            // snapshot: the DC-in SMC keys exist on laptops too, so a transient
            // read miss at launch could otherwise show "No battery" with a
            // perfectly real DC-in line under it.
            if let snapshot = monitor.displaySnapshot {
                glance(snapshot)
                details(snapshot)
            } else if monitor.hasBattery {
                Text("Battery reading unavailable right now")
                    .scaledFont(token: .body)
                    .foregroundStyle(Theme.text2)
                    .padding(.vertical, 4)
            } else {
                Text("No battery on this Mac")
                    .scaledFont(token: .body)
                    .foregroundStyle(Theme.text2)
                    .padding(.vertical, 4)
                // Desktop: the DC-in rail is still worth a line, matching the
                // CLI's no-battery fallback.
                if let power = monitor.systemPower {
                    Text("DC-in: " + BatteryFormatter.dcInPower(watts: power.watts, volts: power.volts, amps: power.amps))
                        .scaledFont(token: .small)
                        .foregroundStyle(Theme.text2)
                        .monospacedDigit()
                }
            }

            if monitor.accessories.isEmpty {
                Spacer(minLength: 0)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Accessories")
                        .scaledFont(token: .heading)
                        .foregroundStyle(Theme.text)
                    if scrollsAccessories {
                        // Scrolls when the list is long, so the battery tiles
                        // above and the footer below stay put.
                        ScrollView {
                            accessoriesList
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        accessoriesList
                    }
                }
                .glassCard()
            }

            footer
        }
    }

    private var settingsPane: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Button("Back", systemImage: "chevron.left", action: showMain)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Back")
                Text("Settings").scaledFont(token: .heading)
                Spacer()
            }
            // Fit the form to the popover height (which the accessory list sizes),
            // so the grouped form scrolls internally instead of clipping. The 64
            // is the header row plus padding above, which scales with the text.
            SettingsView(embedded: true, embeddedHeight: max(0, popoverHeight - 64 * scale))
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: - Navigation

    private func showSettings() {
        // Keep the popover open across outside clicks so licence-key entry isn't
        // lost when the user switches apps to copy the key.
        MenuActions.shared.setPopoverSticky(true)
        pane = .settings
    }

    private func showMain() {
        MenuActions.shared.setPopoverSticky(false)
        pane = .main
    }

    // MARK: - Sections

    /// The WhatX popover header: app tile, name, a one-line status, and
    /// Settings on the right. Same layout in every WhatX app.
    private var titleBar: some View {
        HStack(spacing: 11) {
            appTile
            VStack(alignment: .leading, spacing: 1) {
                Text("WhatBattery")
                    .scaledFont(token: .title)
                    .tracking(Theme.tightTracking)
                if let status = headerStatus {
                    Text(status)
                        .scaledFont(token: .detail)
                        .foregroundStyle(Theme.text2)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: 8)
            Button(action: showSettings) {
                Image(systemName: "gearshape")
                    .scaledFont(size: 14)
                    .frame(width: 28, height: 28)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .help("Settings")
            .accessibilityLabel("Settings")
            .padding(3)
            .background(Theme.fill, in: .capsule)
        }
        // With the pane's own 12, this puts the header 14 from the sides and
        // top, and 12 above the tiles once the stack's 8 spacing is added.
        .padding(.horizontal, 2)
        .padding(.top, 2)
        .padding(.bottom, 4)
    }

    /// The app's own tile: the menu bar glyph, white on a dark rounded square,
    /// the same in light and dark mode.
    private var appTile: some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Image(systemName: MenuBarGlyph.symbolName(for: monitor.snapshot))
            .scaledFont(size: 17, weight: .medium)
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(
                LinearGradient(
                    colors: [Color(red: 0x3A / 255, green: 0x3A / 255, blue: 0x40 / 255),
                             Color(red: 0x1C / 255, green: 0x1C / 255, blue: 0x20 / 255)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                in: shape
            )
            .overlay(shape.strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
            .accessibilityHidden(true)
    }

    /// The same charge-state text the Charge tile shows ("Fully charged"), or
    /// nothing before the first reading.
    private var headerStatus: String? {
        monitor.displaySnapshot.flatMap(Self.chargeState)
    }

    /// The state half of the charge line, capitalised: "82%, charging" gives
    /// "Charging". Nil when the line does not lead with the percentage.
    private static func chargeState(_ snapshot: BatterySnapshot) -> String? {
        let percent = "\(snapshot.currentChargePercent)%"
        let line = BatteryFormatter.chargeLine(snapshot, includeTimeEstimate: false)
        guard line.hasPrefix(percent + ", ") else { return nil }
        let state = line.dropFirst(percent.count + 2)
        return state.prefix(1).uppercased() + state.dropFirst()
    }

    /// Charge, health, power and temperature as a two-by-two grid of tiles.
    private func glance(_ snapshot: BatterySnapshot) -> some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                chargeTile(snapshot)
                healthTile(snapshot)
            }
            GridRow {
                // The reading large, the charger under it: the combined line
                // ("0.0 W  (96W charger)") was too long for a tile.
                GlanceTile(
                    "Power",
                    value: BatteryFormatter.powerLine(snapshot, includeAdapter: false),
                    detail: snapshot.adapter?.label.map(BatteryFormatter.chargerName),
                    systemImage: "powerplug.fill",
                    iconColor: Theme.textColor(.info),
                    isIdle: GlanceIdle.power(snapshot)
                )
                GlanceTile(
                    "Temperature",
                    value: BatteryFormatter.temperature(snapshot.temperatureCelsius, unit: tempUnit),
                    systemImage: "thermometer.medium",
                    iconColor: Theme.purple,
                    isIdle: GlanceIdle.temperature(snapshot)
                )
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func chargeTile(_ snapshot: BatterySnapshot) -> some View {
        // The percentage big, the state ("Charging", "On battery") under it.
        GlanceTile(
            "Charge",
            value: "\(snapshot.currentChargePercent)%",
            detail: Self.chargeState(snapshot),
            systemImage: snapshot.chargingState == .charging ? "bolt.fill" : "battery.75percent",
            iconColor: Theme.levelText(snapshot.currentChargePercent)
        )
    }

    private func healthTile(_ snapshot: BatterySnapshot) -> some View {
        // Capacity detail is Pro; the free popover shows the percentage.
        let capacity: String? = {
            guard proStatus.isUnlocked, snapshot.fullChargeCapacitymAh > 0, snapshot.designCapacitymAh > 0 else { return nil }
            return "\(BatteryFormatter.milliampHours(snapshot.fullChargeCapacitymAh)) of \(BatteryFormatter.milliampHours(snapshot.designCapacitymAh))"
        }()
        return GlanceTile(
            "Battery Health",
            value: BatteryFormatter.healthPercent(snapshot.healthPercent),
            detail: capacity,
            systemImage: "heart.fill",
            iconColor: snapshot.healthPercent.map(Theme.healthText) ?? Theme.text2
        ) {
            if let health = snapshot.healthPercent {
                HealthBar(percent: health, compact: true)
                    .padding(.top, 8)
            }
        }
    }

    @ViewBuilder
    private func details(_ snapshot: BatterySnapshot) -> some View {
        // One card of rows split by hairlines, rather than loose lines of text.
        VStack(alignment: .leading, spacing: 0) {
            if let estimate = BatteryFormatter.timeEstimate(snapshot) {
                row(estimate.label, estimate.value)
                hairline
            }
            row("Cycles", "\(snapshot.cycleCount)")
            hairline
            row("Voltage", BatteryFormatter.voltage(snapshot.voltageMillivolts))
        }
        .glassCard(padding: 0)
    }

    private var hairline: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(height: 0.5)
            .padding(.horizontal, 12)
    }

    private var accessoriesList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(monitor.accessories) { accessory in
                HStack(spacing: 8) {
                    Image(systemName: AccessoryFormatting.symbol(for: accessory.kind))
                        .frame(width: 18)
                        .foregroundStyle(Theme.text2)
                    Text(accessory.name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 8)
                    if accessory.isAvailable {
                        Text(AccessoryFormatting.levels(accessory))
                            .monospacedDigit()
                    } else {
                        Text("Battery Unavailable")
                            .foregroundStyle(Theme.text2)
                    }
                }
                .scaledFont(token: .body)
            }
        }
    }

    /// The footer rows in one card, like the other areas of the popover, with
    /// the details card's hairline between rows.
    private var footer: some View {
        VStack(alignment: .leading, spacing: 0) {
            menuRow("macwindow", "Open WhatBattery") {
                MenuActions.shared.openMainWindow()
            }
            // Plugin-contributed rows (e.g. "Lifetime Analyzer…"). Empty until a
            // plugin registers one.
            ForEach(PluginRegistry.shared.menuItems) { item in
                hairline
                menuRow(nil, item.title) { item.action() }
            }
            hairline
            // The version sits over the Quit row's trailing end, so the row's
            // hover fill spans the card while the version stays its own link.
            menuRow("power", "Quit WhatBattery") {
                NSApplication.shared.terminate(nil)
            }
            .overlay(alignment: .trailing) {
                footerTrailing
                    .padding(.trailing, 12)
            }
        }
        // Square row fills, cut to the card's corners.
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
        .glassCard(padding: 0)
    }

    @ViewBuilder
    private var footerTrailing: some View {
        if let update = updates.available {
            // An update is available: nudge to the main window, where the
            // banner hosts the install flow (the popover is transient and
            // would dismiss mid-install).
            Button("Update to v\(update.version)") {
                MenuActions.shared.openMainWindow()
            }
            .buttonStyle(.borderless)
            .scaledFont(token: .detail)
            .help("Open WhatBattery to install the update")
            .fixedSize()
        } else {
            // Clickable version, opens the GitHub release notes for this build.
            Link("v\(Self.appVersion)", destination: Self.releaseURL)
                .scaledFont(token: .detail)
                .foregroundStyle(Theme.text2)
                .help("Release notes on GitHub")
                .fixedSize()
        }
    }

    /// The app version from the bundle, falling back to a dev string.
    static var appVersion: String { AppInfo.version }

    /// UserDefaults key for the solid popover background setting.
    static let solidBackgroundKey = "solidPopoverBackground"

    /// The GitHub release page for this version. A pre-release/dev build has no
    /// tag, so this links to the releases list instead.
    static var releaseURL: URL { AppInfo.releaseURL }

    /// A full-width menu row: icon, title, hover highlight.
    private func menuRow(_ symbol: String?, _ title: String, action: @escaping () -> Void) -> some View {
        MenuRowButton(symbol: symbol, title: title, action: action)
    }

    // MARK: - Row helper

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .foregroundStyle(Theme.text2)
            Spacer(minLength: 8)
            Text(value)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
        .scaledFont(token: .body)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }
}

/// A footer row of the popover, with the WhatX hover highlight.
private struct MenuRowButton: View {
    let symbol: String?
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                // 13 pt draws these symbols about 16 pt across.
                Image(systemName: symbol ?? "chevron.right")
                    .scaledFont(size: 13)
                    .foregroundStyle(Theme.text2)
                    .frame(width: 16)
                    .opacity(symbol == nil ? 0 : 1)
                    .accessibilityHidden(true)
                Text(title)
                    .scaledFont(token: .body)
                Spacer(minLength: 0)
            }
            // The card's inner side padding, as in the details rows.
            .padding(.horizontal, 12)
            .frame(height: 34)
        }
        // A row inside the footer card: a square fill that the card clips to
        // its corners, and no shrink on press.
        .buttonStyle(HoverPressStyle(cornerRadius: 0, scalesOnPress: false))
    }
}
