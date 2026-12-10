import SwiftUI
import AppKit
import Combine
import CoreBluetooth
import WhatBatteryCore
import WhatBatteryAppKit
import WhatBatteryPlugins

/// The menu bar status item, its popover, the main window and the settings
/// window are all managed in AppKit by the delegate (SwiftUI's MenuBarExtra
/// can't do a right-click menu). SwiftUI's `App` is kept only to host the
/// delegate and to supply the main menu, whose Edit items make Cmd-C/V work in
/// text fields such as the licence key. `App` needs one scene, so it gets an
/// unused `Settings` scene.
///
/// Built with the macOS 27 SDK, that scene opens its window at launch (on
/// macOS 26 as well as 27), so on macOS 15+ it is suppressed. The modifier
/// needs macOS 15 and a scene body can't branch on `#available`, hence two
/// `App` types chosen here. macOS 14's own SwiftUI predates the launch change.
///
/// Don't swap the placeholder for a hidden `MenuBarExtra`: SwiftUI still
/// creates a status item for it, saved as hidden under `Item-0`, which pushes
/// the real icon to `Item-1` (losing its saved position) and hides the icon of
/// any older version run afterwards.
@main
enum WhatBatteryMain {
    static func main() {
        if #available(macOS 15, *) {
            WhatBatteryLaunchSuppressedApp.main()
        } else {
            WhatBatteryApp.main()
        }
    }
}

@available(macOS 15, *)
struct WhatBatteryLaunchSuppressedApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
            .defaultLaunchBehavior(.suppressed)
            .commands { SettingsCommand() }
    }
}

struct WhatBatteryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
            .commands { SettingsCommand() }
    }
}

/// Cmd-, (the app menu's Settings item) would otherwise open the empty
/// placeholder scene above as a blank "WhatBattery Settings" window. Send it to
/// the real settings window the delegate owns instead.
struct SettingsCommand: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { MenuActions.shared.openSettings() }
                .keyboardShortcut(",")
        }
    }
}

/// Bridges menu/popover actions to the AppKit controllers the delegate owns, so
/// SwiftUI views hosted in the popover (which are outside the scene graph and
/// can't use `openWindow` / `SettingsLink`) can still open the window and
/// settings.
@MainActor
final class MenuActions {
    static let shared = MenuActions()
    var openMainWindow: () -> Void = {}
    var openSettings: () -> Void = {}
    /// Keep the popover open across clicks outside it (so licence-key entry in the
    /// settings pane isn't lost), or restore the default transient behavior.
    var setPopoverSticky: (Bool) -> Void = { _ in }
}

#if DEBUG
/// Development-only launch arguments for screen captures that must stay on
/// the laptop's built-in display, leave the focus where it is, and not switch
/// the system appearance. None of this is compiled into release builds.
enum DebugLaunch {
    private static var arguments: [String] { ProcessInfo.processInfo.arguments }

    /// `-WhatBatteryBuiltInDisplay`: windows and the popover open on the
    /// built-in display, and the app does not activate.
    static var builtInDisplay: Bool { arguments.contains("-WhatBatteryBuiltInDisplay") }

    /// `-WhatBatteryLogStatusItemScreen`: logs which display holds the
    /// status item, to stderr.
    static var logStatusItemScreen: Bool { arguments.contains("-WhatBatteryLogStatusItemScreen") }

    /// `-WhatBatteryAppearance light|dark`.
    static var appearance: NSAppearance? {
        guard let index = arguments.firstIndex(of: "-WhatBatteryAppearance"),
              arguments.indices.contains(index + 1) else { return nil }
        switch arguments[index + 1] {
        case "light": return NSAppearance(named: .aqua)
        case "dark": return NSAppearance(named: .darkAqua)
        default: return nil
        }
    }

    /// `-WhatBatteryTab mac|apps|charging|sleep|iDevice|accessories|history`:
    /// the window opens on that tab.
    static var tab: String? { value(after: "-WhatBatteryTab") }

    /// `-WhatBatteryPopoverSettings`: the popover opens on its settings pane.
    static var popoverSettings: Bool { arguments.contains("-WhatBatteryPopoverSettings") }

    private static func value(after flag: String) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var builtInScreen: NSScreen? {
        NSScreen.screens.first { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            return number.map { CGDisplayIsBuiltin($0) != 0 } ?? false
        }
    }

    /// An invisible 1 pt window just under the built-in display's menu bar,
    /// near its right end where status items sit, for the popover to anchor
    /// to. The popover itself is the real one.
    static func builtInMenuBarAnchor() -> NSWindow? {
        guard let screen = builtInScreen else { return nil }
        let visible = screen.visibleFrame
        let window = NSWindow(
            contentRect: NSRect(x: visible.maxX - 220, y: visible.maxY - 1, width: 1, height: 1),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.level = .statusBar
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        return window
    }
}
#endif

/// Owns the menu bar status item and the main window. Menu-bar-only app
/// (`.accessory`: no Dock icon, no app menu).
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let monitor = BatteryMonitor()

    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var cancellables: Set<AnyCancellable> = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        bootstrapPlugins(registry: .shared)
        Task { @MainActor in
            for hook in PluginRegistry.shared.launchHooks {
                await hook()
            }
        }
        // `monitor` is a stored property, so its first battery read ran before
        // the line above registered any sample hook: that snapshot went
        // nowhere. Read again now the plugins are listening, so the samplers
        // do not miss the launch sample and ChargingView has a snapshot to
        // describe rather than waiting up to five seconds for the timer. The
        // accessory read follows the same rule and only happens here: the
        // monitor deliberately takes no init-time accessory read at all.
        monitor.refresh()
        monitor.refreshAccessories()

        // Start the Bluetooth connect/disconnect watcher at launch when the
        // policy says it is safe and justified: permission already granted
        // (cannot prompt), or not-yet-asked with the menu bar accessory
        // readout switched on (a prompt is then justified). Denied/restricted
        // never start. Without this, a newly connected accessory took up to
        // the 5-minute poll to appear anywhere; the lazy tab-open start
        // remains for fresh installs, so a user who never touches accessories
        // is still never prompted. Guarded to a real bundle with the Bluetooth
        // usage string, so `swift run` never touches the permission machinery.
        if Bundle.main.bundleIdentifier != nil,
           Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil,
           AccessoryWatchLaunchPolicy.shouldStartAtLaunch(
               authorization: CBCentralManager.authorization,
               readoutEnabled: UserDefaults.standard.bool(forKey: MenuBarAccessoryDefaults.enabledKey)
           ) {
            // The init-time accessory read is already in flight; don't spawn a
            // second system_profiler alongside it.
            monitor.startAccessoryWatchingIfNeeded(refreshImmediately: false)
        }

        // Free in-app updater: one check at launch, then every 6h.
        UpdateChecker.shared.start()

        MenuActions.shared.openMainWindow = { [weak self] in self?.showMainWindow() }
        MenuActions.shared.openSettings = { [weak self] in self?.showSettings() }
        MenuActions.shared.setPopoverSticky = { [weak self] sticky in
            // Sticky = stays open until explicitly closed, so the user can switch
            // apps to grab their licence key without the popover dismissing.
            self?.popover.behavior = sticky ? .applicationDefined : .transient
        }

        setUpStatusItem()
        setUpPopover()

        // Both the glyph (charging / fill / desktop) and the title (badge, plus
        // any Pro accessory readout) track live state. Rebuild when the battery,
        // the accessory list, the Pro unlock state, or the settings change.
        let rebuild: () -> Void = { [weak self] in self?.refreshStatusItem() }
        monitor.$snapshot.receive(on: RunLoop.main).sink { _ in rebuild() }.store(in: &cancellables)
        monitor.$accessories.receive(on: RunLoop.main).sink { _ in rebuild() }.store(in: &cancellables)
        PluginRegistry.shared.proStatus.$isUnlocked.receive(on: RunLoop.main).sink { _ in rebuild() }.store(in: &cancellables)
        // Debounced: a single Settings save can write several keys at once
        // (enabled + mode + pinned), so coalesce the burst into one rebuild.
        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .debounce(for: .milliseconds(100), scheduler: RunLoop.main)
            .sink { _ in rebuild() }
            .store(in: &cancellables)

        #if DEBUG
        // Development only: light or dark inside the app, so a capture does
        // not have to switch the system appearance (which changes every
        // screen). The popover follows NSApp's appearance already.
        if let appearance = DebugLaunch.appearance {
            NSApp.appearance = appearance
        }
        // Development only: open the main window at launch, through the same
        // call the popover's "Open WhatBattery" row makes, so the window can be
        // checked where clicking the menu bar item is not possible. Not
        // compiled into release builds.
        if ProcessInfo.processInfo.arguments.contains("-WhatBatteryOpenWindow") {
            MenuActions.shared.openMainWindow()
        }
        // Same idea for the popover: opened under the status item button,
        // without activating the app, so a capture does not take focus.
        // Deferred until the menu bar has placed the button. Not the same as
        // a click: the app stays inactive and the popover never becomes key,
        // so check focus or dismissal behaviour with a real click.
        // With -WhatBatteryBuiltInDisplay the same popover opens under a
        // stand-in anchor at the built-in display's menu bar instead, without
        // activating the app.
        if ProcessInfo.processInfo.arguments.contains("-WhatBatteryOpenPopover") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self else { return }
                let anchorView: NSView
                if DebugLaunch.builtInDisplay, let anchor = DebugLaunch.builtInMenuBarAnchor(),
                   let content = anchor.contentView {
                    self.debugPopoverAnchor?.close()
                    self.debugPopoverAnchor = anchor
                    anchorView = content
                } else if let button = self.statusItem.button {
                    anchorView = button
                } else {
                    FileHandle.standardError.write(Data("no popover anchor: the status item has no button\n".utf8))
                    return
                }
                self.showPopover(relativeTo: anchorView, activate: false)
                // Logs where the popover landed against the anchor it used:
                // under a new SDK a popover that shrinks after opening keeps
                // its bottom edge, leaving a gap below the menu bar.
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self, weak anchorView] in
                    guard let popoverWindow = self?.popover.contentViewController?.view.window else {
                        FileHandle.standardError.write(Data("frame log: the popover has no window (not shown, or closed)\n".utf8))
                        return
                    }
                    guard let anchor = anchorView?.window?.frame else {
                        FileHandle.standardError.write(Data("frame log: the anchor has no window\n".utf8))
                        return
                    }
                    FileHandle.standardError.write(Data(
                        "anchor window frame \(anchor), popover window frame \(popoverWindow.frame), gap \(anchor.minY - popoverWindow.frame.maxY)\n".utf8
                    ))
                }
            }
        }
        if DebugLaunch.logStatusItemScreen {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                let window = self?.statusItem.button?.window
                let screen = window?.screen
                let number = screen?.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
                FileHandle.standardError.write(Data(
                    "status item window frame \(window?.frame ?? .zero), screen \(screen?.frame ?? .zero), built-in \(number.map { CGDisplayIsBuiltin($0) != 0 } ?? false)\n".utf8
                ))
            }
        }
        #endif
    }

    // MARK: - Status item

    /// The symbol currently on the button, so a tick that lands on the same
    /// state does not rebuild the image.
    private var statusSymbolName: String?

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageLeading
        button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize(for: .small), weight: .regular)
        refreshStatusItem()
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    /// Rebuild the whole status item: the state-driven glyph, then the title.
    private func refreshStatusItem() {
        refreshStatusGlyph()
        refreshStatusTitle()
    }

    /// The state-driven glyph: bolt on power, quartile fill discharging, a power
    /// plug on a desktop. Only touches the button image when the symbol changed.
    private func refreshStatusGlyph() {
        guard let button = statusItem?.button else { return }
        let name = MenuBarGlyph.symbolName(for: monitor.snapshot)
        let description = MenuBarGlyph.accessibilityDescription(for: monitor.snapshot)
        // On the BUTTON, not (only) the image: an NSButton with visible title
        // text resolves its VoiceOver label from that text, so an image-level
        // description never gets read while a badge is shown, which is the
        // default. The button label wins regardless of badge choice.
        button.setAccessibilityLabel(description)
        guard name != statusSymbolName else { return }
        // Fall back to the full battery if a symbol is ever missing on an older
        // macOS, rather than blanking the menu bar item.
        guard let icon = NSImage(systemSymbolName: name, accessibilityDescription: description)
            ?? NSImage(systemSymbolName: "battery.100percent", accessibilityDescription: description) else { return }
        // A template image so the glyph adapts to the light / dark menu bar.
        icon.isTemplate = true
        button.image = icon
        statusSymbolName = name
    }

    /// Build the status title: the badge the user chose (charge %, health %, or
    /// nothing), plus (Pro, when enabled in Settings) one or all connected
    /// accessories as "icon NN%". Empty on a Mac with no battery and no
    /// accessory to show, leaving just the glyph.
    private func refreshStatusTitle() {
        guard let button = statusItem?.button else { return }
        let font = button.font ?? .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize(for: .small), weight: .regular)
        let title = NSMutableAttributedString()

        if let snapshot = monitor.snapshot {
            switch MenuBarBadge.current {
            case .charge:
                title.append(NSAttributedString(string: " \(snapshot.currentChargePercent)%"))
            case .health:
                if let health = snapshot.healthPercent {
                    title.append(NSAttributedString(string: " \(Int(health.rounded()))%"))
                }
            case .none:
                break
            }
        }

        for item in menuBarAccessoryItems() {
            title.append(NSAttributedString(string: title.length == 0 ? " " : "  "))
            title.append(symbolAttachment(item.symbol, font: font))
            title.append(NSAttributedString(string: " \(item.percent)%"))
        }

        title.addAttributes(
            [.font: font, .foregroundColor: NSColor.labelColor],
            range: NSRange(location: 0, length: title.length)
        )
        button.attributedTitle = title
    }

    /// The accessory readouts to show in the menu bar, honoring the Pro gate and
    /// the user's Settings choices. Empty unless Pro is unlocked and the feature
    /// is switched on. A pinned device that is disconnected (or reports nothing)
    /// simply drops out.
    private func menuBarAccessoryItems() -> [(symbol: String, percent: Int)] {
        guard PluginRegistry.shared.proStatus.isUnlocked else { return [] }
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: MenuBarAccessoryDefaults.enabledKey) else { return [] }

        let available = monitor.accessories.filter { $0.isAvailable }
        switch MenuBarAccessoryDefaults.mode(defaults) {
        case .all:
            return available.compactMap { accessory in
                accessory.lowestPercent.map { (AccessoryFormatting.symbol(for: accessory.kind), $0) }
            }
        case .one:
            let pinnedId = defaults.string(forKey: MenuBarAccessoryDefaults.pinnedIdKey) ?? ""
            guard let accessory = available.first(where: { $0.id == pinnedId }),
                  let percent = accessory.lowestPercent else { return [] }
            return [(AccessoryFormatting.symbol(for: accessory.kind), percent)]
        }
    }

    /// A template-image text attachment for an accessory's SF Symbol, sized to and
    /// vertically centered on the menu bar font so it sits on the baseline.
    private func symbolAttachment(_ symbolName: String, font: NSFont) -> NSAttributedString {
        let config = NSImage.SymbolConfiguration(pointSize: font.pointSize, weight: .regular)
        guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else {
            return NSAttributedString(string: "")
        }
        image.isTemplate = true
        let attachment = NSTextAttachment()
        attachment.image = image
        let size = image.size
        attachment.bounds = CGRect(x: 0, y: (font.capHeight - size.height) / 2, width: size.width, height: size.height)
        return NSAttributedString(attachment: attachment)
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        // A left-click toggles the rich popover; a right-click shows the menu.
        if NSApp.currentEvent?.type == .rightMouseUp {
            showRightClickMenu()
        } else {
            togglePopover(sender)
        }
    }

    // MARK: - Popover (left click)

    private func setUpPopover() {
        popover.behavior = .transient
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }
        showPopover(relativeTo: sender, activate: true)
    }

    /// Opens the popover under `anchor`: the status item button, or in a
    /// DEBUG capture a stand-in on another display.
    private func showPopover(relativeTo anchor: NSView, activate: Bool) {
        // Recreate the content each open so the popover always starts on the main
        // pane (rather than relying on a SwiftUI lifecycle reset, which an NSPopover
        // does not fire reliably for a reused hosting controller). Start transient;
        // the settings pane flips it sticky while it is open.
        popover.behavior = .transient
        // Size against the display holding the status item, not NSScreen.main
        // (the focused display), so a popover opened on a short secondary screen
        // is bounded by that screen rather than by a taller primary one.
        let available = anchor.window?.screen?.visibleFrame.height
        popover.contentViewController = NSHostingController(
            rootView: MenuContentView(monitor: monitor, availableHeight: available)
        )
        // A popover defaults to the vibrant appearance, which blends the
        // label colours with whatever is behind it and leaves the text a
        // washed grey. The plain light or dark appearance draws it solid.
        matchPopoverAppearance()
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        guard activate else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.contentViewController?.view.window?.makeKey()
    }

    #if DEBUG
    /// Keeps the DEBUG built-in-display popover anchor alive while shown.
    private var debugPopoverAnchor: NSWindow?
    #endif

    /// Plain light or dark, following the system, and re-applied if the
    /// system switches while the popover is open.
    private func matchPopoverAppearance() {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        popover.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        if appearanceObservation == nil {
            appearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
                Task { @MainActor in self?.matchPopoverAppearance() }
            }
        }
    }

    private var appearanceObservation: NSKeyValueObservation?

    func closePopover() {
        popover.performClose(nil)
    }

    // MARK: - Right click menu

    private func showRightClickMenu() {
        // Don't leave the left-click popover open behind the menu.
        if popover.isShown { closePopover() }
        let menu = NSMenu()
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        menu.addItem(withTitle: "About WhatBattery", action: #selector(showAbout), keyEquivalent: "")
        menu.addItem(withTitle: "WhatBattery on GitHub", action: #selector(openGitHub), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit WhatBattery", action: #selector(quit), keyEquivalent: "q")
        for item in menu.items where item.action != nil { item.target = self }

        // Attaching the menu makes the next click show it; reset to nil afterward
        // so left-clicks return to toggling the popover.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(AppInfo.githubURL)
    }

    @objc private func checkForUpdates() {
        UpdateChecker.shared.check(silent: false)
    }

    @objc private func showSettings() {
        closePopover()
        settingsWindow = present(settingsWindow, title: "WhatBattery Settings", width: 420, height: 560, resizable: true) {
            SettingsView()
        }
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    // MARK: - Windows

    private func showMainWindow() {
        closePopover()
        if mainWindow == nil {
            // Open tall enough to show the full This Mac tab without scrolling;
            // still resizable, and the content scrolls if shrunk or on a short
            // display.
            // 840 matches MainWindowView's own minWidth (seven tabs need it);
            // a smaller opening size would be silently corrected up to the
            // SwiftUI minimum on the next run-loop tick anyway, but opening at
            // the right size avoids a visible snap on first launch.
            let window = makeWindow(title: "WhatBattery", width: 840, height: 880, resizable: true, unifiedSidebar: true) {
                MainWindowView(monitor: monitor)
            }
            mainWindow = window
            #if DEBUG
            if DebugLaunch.builtInDisplay, let screen = DebugLaunch.builtInScreen {
                // Full height, so a capture shows as much of a long tab as fits.
                let visible = screen.visibleFrame
                let width = window.frame.width
                window.setFrame(NSRect(x: visible.midX - width / 2, y: visible.minY, width: width, height: visible.height), display: false)
            }
            #endif
        }
        #if DEBUG
        // A capture on the built-in display must not take focus from
        // whatever is being typed into on another screen.
        if DebugLaunch.builtInDisplay {
            mainWindow?.orderFrontRegardless()
            return
        }
        #endif
        NSApp.activate(ignoringOtherApps: true)
        mainWindow?.makeKeyAndOrderFront(nil)
    }

    /// Open (creating if needed) an AppKit window hosting SwiftUI content. We
    /// host these ourselves rather than use the SwiftUI Settings scene because
    /// the `showSettingsWindow:` selector is unreliable for an `.accessory` app.
    private func present<Content: View>(
        _ existing: NSWindow?,
        title: String,
        width: CGFloat,
        height: CGFloat,
        resizable: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> NSWindow {
        let window = existing ?? makeWindow(title: title, width: width, height: height, resizable: resizable, content: content)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        return window
    }

    private func makeWindow<Content: View>(
        title: String,
        width: CGFloat,
        height: CGFloat,
        resizable: Bool,
        unifiedSidebar: Bool = false,
        @ViewBuilder content: () -> Content
    ) -> NSWindow {
        var style: NSWindow.StyleMask = [.titled, .closable, .miniaturizable]
        if resizable { style.insert(.resizable) }
        // The WhatX window: content runs under a transparent title bar, so the
        // sidebar reaches the top edge with the window buttons inside it,
        // instead of sitting below a separate grey bar.
        if unifiedSidebar { style.insert(.fullSizeContentView) }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: style,
            backing: .buffered,
            defer: false
        )
        window.title = title
        window.isReleasedWhenClosed = false
        if unifiedSidebar {
            window.titlebarAppearsTransparent = true
            // The content draws its own left-aligned page header in the
            // title bar's band; the centred title would sit on top of it.
            window.titleVisibility = .hidden
            window.toolbarStyle = .unified
        }
        let hosting = NSHostingController(rootView: content())
        window.contentViewController = hosting
        // Assigning the hosting controller resizes the window to the SwiftUI
        // fitting size, which collapses a ScrollView to its minimum. Force the
        // size we asked for: the requested rect for a resizable window (so it
        // opens at full height), or the view's own fitting size for a fixed one.
        if resizable {
            // Don't open taller than the screen on a small display; the content
            // scrolls if clamped.
            let maxHeight = (NSScreen.main?.visibleFrame.height ?? height) - 40
            window.setContentSize(NSSize(width: width, height: min(height, maxHeight)))
        } else {
            window.setContentSize(hosting.view.fittingSize)
        }
        window.center()
        return window
    }
}
