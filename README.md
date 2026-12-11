# WhatBattery

[![Latest release](https://img.shields.io/github/v/release/darrylmorley/whatbattery)](https://github.com/darrylmorley/whatbattery/releases/latest)
[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B%20Apple%20Silicon-blue)](https://github.com/darrylmorley/whatbattery)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![WhatBattery Pro](https://img.shields.io/badge/WhatBattery%20Pro-%C2%A39.99-orange)](https://www.whatbattery.app/pro/)

<img src="https://www.whatbattery.app/img/screenshot-mac.png" width="560" alt="WhatBattery's This Mac tab: battery health to one decimal place, cycle count, condition, and live power" />

True battery health, live power and history for your Mac, iPhone, iPad and Bluetooth accessories. Free and open source, with an optional one-time Pro licence.

## Features

- **Battery health and cycle count** to one decimal place, not rounded. Free, with Pro detail: the mAh capacities are Pro.
- **Live power** in and out, with the charger, voltage and temperature. Free.
- **Service condition**, the same verdict System Settings gives. Free.
- **Bluetooth accessory levels**, with AirPods shown per bud and case. Free.
- **Lifetime Analyzer**: charge, temperature and power history, including history from before you installed, plus export and reports. Pro.
- **Sleep diagnosis**: drain while asleep, wakes, wake reasons, and what is holding the Mac awake. Pro.
- **iPhone and iPad battery**, read from the Mac over a cable or Wi-Fi. Pro.
- **Health history, battery runway and anonymous wear comparison**. Pro.
- **Charging sessions, charger verdicts and apps ranked by live watts**. Pro.
- **Cells and internals, alerts and accessory forecasts**. Pro.

All features: [whatbattery.app/features](https://www.whatbattery.app/features/)

## Install

Visit [whatbattery.app](https://www.whatbattery.app) for an overview and screenshots, or install directly below.

Download the latest `WhatBattery.zip` from the [Releases page](https://github.com/darrylmorley/whatbattery/releases/latest), unzip, and drag `WhatBattery.app` to `/Applications`.

The app is signed with a Developer ID and notarised by Apple, so there are no Gatekeeper warnings.

It's not on the Mac App Store on purpose: App Sandbox blocks the low-level IOKit and SMC reads WhatBattery depends on, and reading a connected iPhone or iPad uses a private framework that the store doesn't allow, so it ships signed and notarised outside the store instead.

Requires macOS 14 (Sonoma) or later, Apple Silicon only. Intel support is feasible later (AppleSmartBattery and the SMC exist on Intel too) but is out of scope for now.

> **Note:** the manual install gives you the menu bar app. A `whatbattery` CLI is bundled inside the `.app` at `WhatBattery.app/Contents/Helpers/whatbattery` and is not on your PATH by default. Install via Homebrew to get the CLI set up automatically, or symlink it yourself (see below).

### Homebrew

```bash
brew install --cask darrylmorley/whatbattery/whatbattery
```

This installs the menu bar app and symlinks the `whatbattery` CLI into your PATH.

## Command-line interface

A `whatbattery` binary ships alongside the menu bar app, driven by the same reader:

```text
$ whatbattery

Model         MacBook Pro (14-inch, M5)
Health        99.6% (6,225 / 6,249 mAh)
Charge        100%, fully charged
Cycles        42 (design 1000)
Temperature   30.4°C
Power         0.0 W  (100W pd charger)
Voltage       13.21 V
Current       +0.00 A (gauge)
```

The bracketed mAh capacities on the Health line are Pro, matching the app; without
a licence that line is the percentage alone. `Current` is the battery gauge's own
reading, so it will not always multiply out against `Power`, which is measured on
the system's live power rail.

Flags:

```bash
whatbattery                # human-readable battery summary
whatbattery --json         # structured JSON, pipe into jq
whatbattery --watch        # live, refreshes as values change (Ctrl+C to exit)
whatbattery --idevice      # read a connected iPhone / iPad's battery (Pro)
whatbattery --accessories  # Bluetooth accessory battery levels (keyboard, mouse, AirPods)
whatbattery --version
whatbattery --help
```

Pro from the command line:

```bash
whatbattery --report                       # Pro: one-page battery report (current + lifetime + runway forecast)
whatbattery --charging                     # Pro: latest charger verdict and recent charges
whatbattery --export csv --range month     # Pro: export logged history (csv|json, week|month|year|all)
whatbattery --activate XXXX-XXXX-XXXX-XXXX # validate and store a Pro licence
whatbattery --licence                      # show current licence status
whatbattery --deactivate                   # remove the stored licence
whatbattery --pro                          # show Pro features, open purchase page
```

If you installed the `.app` manually rather than via Homebrew, symlink the CLI into your PATH:

```bash
ln -s /Applications/WhatBattery.app/Contents/Helpers/whatbattery /usr/local/bin/whatbattery
```

## How it works

WhatBattery reads from Apple's own interfaces. No entitlements, no kernel extension, no helper daemon, and it never writes to the battery or changes charging behaviour:

| Source | What it gives us |
| --- | --- |
| `AppleSmartBattery` (IOKit) | Raw charge capacity, design capacity, cycle count, voltage, temperature, and adapter info. Health is computed from `NominalChargeCapacity / DesignCapacity` (on Apple Silicon `MaxCapacity` is a pinned percentage, so it is never used). |
| `AppleSmartBattery` → `BatteryData` / `LifetimeData` (IOKit) | The nested dictionary the gauge keeps and macOS never surfaces: per-cell voltage, learned capacity (`Qmax`) and resistance, the cycle count at the last recalibration, and lifetime temperature, voltage and current extremes covering the pack's whole life. Feeds the Pro "Cells and internals" card. |
| SMC power rails | Live power in and out: `PPBR` for the live battery rail (the fuel-gauge `BatteryPower` sits stale on Apple Silicon), `VD0R / ID0R / PDTR` for DC-in. Read-only; degrades to nil if the SMC open is refused. |
| `system_profiler SPPowerDataType` | The battery "Condition" line, which matches System Settings, and the `Maximum Capacity` percentage, shown beside WhatBattery's unrounded figure whenever the two differ. The IOPowerSources `BatteryHealth` key is not used: it reported "Check Battery" on a healthy battery, so it is unreliable. |
| `IODeviceTree` / `IOPlatformExpertDevice` / `sysctl` | Marketing model name, regulatory model number, model identifier, chip, and serial. |
| `MobileDevice.framework` diagnostics relay | For a connected iPhone or iPad, the device's `AppleSmartBattery` node over the lockdown relay (the same path Finder and Xcode use), mapped through the same health math as the Mac. |
| Bluetooth (`IORegistry` `BatteryPercent` + `system_profiler SPBluetoothDataType`) | Battery levels for connected Bluetooth accessories (keyboard, mouse, trackpad, AirPods). macOS asks for Bluetooth access the first time you open the Accessories tab; it is used only to read these levels locally. |
| GATT Battery Service (CoreBluetooth) | Levels for accessories that only publish battery over Bluetooth Low Energy (Logitech MX mice and the like). One bounded read per refresh of already-connected devices: no scanning, no pairing, and it never prompts (it only runs once Bluetooth access is already granted). |
| Per-process energy counters (`libproc`) | The Apps tab's watts: the cumulative energy the kernel bills to each of your processes, diffed between passes. Your own processes only; system daemons refuse the unprivileged read. |

## Build from source

```bash
swift build                  # compile everything
swift run WhatBattery         # run the menu bar app (dev mode, no widget or bundle structure)
swift run whatbattery-cli     # run the CLI
swift test                    # run the test suite
```

Requires Swift 5.9+ (Xcode 15+). `swift run WhatBattery` launches a working dev build, but without the widget extension or a proper `.app` bundle. For a distributable build, use the scripts below.

## Build a distributable .app

```bash
./scripts/smoke-test.sh
```

Builds, assembles a real `WhatBattery.app` (menu bar binary + CLI in `Helpers/` + embedded widget), signs, and runs an alive-after-2s check plus CLI `--version` / `--json` checks. Produces `dist/WhatBattery.app`. A real bundle is required for the menu bar app and notifications.

**Modes:**

| Configuration | Result |
| --- | --- |
| No `.env` | Ad-hoc signed. Works locally; Gatekeeper warns on other Macs. |
| `.env` with `DEVELOPER_ID` | Developer ID signed + hardened runtime. |
| `.env` with `DEVELOPER_ID` + `NOTARY_PROFILE`, run with `--notarise` | Full notarisation + stapled ticket. Gatekeeper-clean for everyone. |

Notarisation uploads the build to Apple, so it only happens with `--notarise` (the release script passes it). Without the flag the script says it skipped notarisation, and the build is not for distribution.

**Cutting a release:**

```bash
# write release-notes/v<version>.md first, then:
./scripts/release.sh <version>
```

The wrapper runs the whole pipeline: bumps the version, builds, signs, notarises, smoke-tests, bumps the local cask, tags and pushes, creates the GitHub release, verifies the uploaded asset's sha, and updates the Homebrew tap. Use `--dry-run` first. Requires `gh` (auth'd) and the env vars from `.env.example`.

## Caveats

- **Apple Silicon only, for now.** WhatBattery targets M1 and later on macOS 14+. Intel is feasible later but unsupported today.
- **Reading an iPhone or iPad needs a one-time trust.** Connect the device with a cable and tap Trust once; after that it can be read over USB or Wi-Fi. The diagnostics relay it uses is a private, undocumented interface whose keys can change between iOS versions, so WhatBattery validates the data it reads and shows a "battery not readable" state rather than bogus numbers if a future iOS changes the fields.
- **No genuine / counterfeit verdict.** There is no public signal that reliably distinguishes a genuine battery on a genuine machine, so WhatBattery shows the trustworthy service condition instead of guessing.
- **Pack manufacturer and manufacture date are not shown.** macOS itself exposes neither cleanly, and the raw blobs don't map to a value we can trust, so they're left out rather than shown wrong.

## Privacy

WhatBattery reads battery and power data locally from your Mac (and from a connected iPhone or iPad over the cable or Wi-Fi). None of it is sent anywhere automatically.

- **No analytics, no telemetry.** The app reads local battery data and nothing else.
- **Bluetooth:** macOS asks for Bluetooth access the first time you open the Accessories tab. It is used only to read the battery level of your connected accessories, locally. Nothing is sent anywhere, and the rest of the app works without it.
- **Licence check:** activating Pro validates the key with the licensing service, and the app rechecks the stored key each time it launches. An unreachable server never removes a valid key.
- **Wear comparison (opt-in, Pro):** when you turn it on, WhatBattery sends four anonymized values at most once a week: model identifier, cycle count rounded down to the hundred, health percent, and how many whole years it has tracked the Mac. Nothing that identifies you, the Mac or your licence.
- **Update checks:** WhatBattery checks the GitHub Releases API for a newer version. No personal data or hardware info is included.

## Contributing

Issues and PRs welcome. The code is small and tries to stay readable.

| Module | Role |
| --- | --- |
| [`Sources/WhatBattery/`](Sources/WhatBattery/) | Menu bar app UI (SwiftUI dropdown, main window, settings pane) |
| [`Sources/WhatBatteryCore/`](Sources/WhatBatteryCore/) | Pure Swift: battery models, health math, and formatters. No IOKit. |
| [`Sources/WhatBatteryDarwinBackend/`](Sources/WhatBatteryDarwinBackend/) | All IOKit / SMC: AppleSmartBattery reader, SMC power reader, system info, iDevice bridge |
| [`Sources/WhatBatteryAppKit/`](Sources/WhatBatteryAppKit/) | Plugin registry and extension points (hooks for Pro features, CLI commands, menu items) |
| [`Sources/WhatBatteryWidget/`](Sources/WhatBatteryWidget/) | WidgetKit extension (desktop widget) |
| [`Sources/WhatBatteryCLI/`](Sources/WhatBatteryCLI/) | CLI binary, shares Core / Backend with the app |

## Credits

Built by [Darryl Morley](https://github.com/darrylmorley), maker of [WhatCable](https://www.whatcable.uk) and [WhatPort](https://www.whatport.app).

The `AppleSmartBattery` and SMC readers are focused copies of the battery code already shipping in WhatCable.
