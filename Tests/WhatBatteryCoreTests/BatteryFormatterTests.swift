import XCTest
@testable import WhatBatteryCore

final class BatteryFormatterTests: XCTestCase {
    // Pinned: these tests assert exact strings and must not depend on the
    // region of the machine running them.
    private let posixLocale = Locale(identifier: "en_US_POSIX")

    func testHealthPercentKeepsOneDecimal() {
        // The bug this guards: 99.5% must not round up to a misleading "100%".
        XCTAssertEqual(BatteryFormatter.healthPercent(99.536, locale: posixLocale), "99.5%")
        XCTAssertEqual(BatteryFormatter.healthPercent(97.1, locale: posixLocale), "97.1%")
    }

    func testHealthPercentCapsAtOneHundred() {
        // A new battery can read slightly over design; cap the display at 100.
        XCTAssertEqual(BatteryFormatter.healthPercent(100.4, locale: posixLocale), "100.0%")
        XCTAssertEqual(BatteryFormatter.healthPercent(100.0, locale: posixLocale), "100.0%")
    }

    func testHealthPercentUnknown() {
        XCTAssertEqual(BatteryFormatter.healthPercent(nil, locale: posixLocale), "Unknown")
    }

    func testHealthLineUsesOneDecimal() {
        let snapshot = BatterySnapshot(
            timestamp: Date(timeIntervalSince1970: 0),
            designCapacitymAh: 6249,
            fullChargeCapacitymAh: 6220,
            healthPercent: 6220.0 / 6249.0 * 100,
            cycleCount: 42,
            designCycleCount: 1000,
            currentChargePercent: 100,
            currentChargemAh: 6220,
            chargingState: .full,
            timeToFullMinutes: nil,
            timeToEmptyMinutes: nil,
            voltageMillivolts: 13222,
            amperageMilliamps: 0,
            powerWatts: 0,
            temperatureCelsius: 30,
            adapter: nil,
            deviceModel: "Mac17,2",
            batterySerial: nil
        )
        // en_US, not POSIX: POSIX defines no thousands grouping, and this test
        // asserts the grouped capacities an English-region user sees.
        let line = BatteryFormatter.health(snapshot, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(line.hasPrefix("99.5%"), "expected 99.5% prefix, got: \(line)")
        XCTAssertTrue(line.contains("6,220"))
        XCTAssertTrue(line.contains("6,249"))
    }

    /// The app hides the raw capacities behind a licence, so the CLI has to be
    /// able to hide them too. The percentage itself is free either way.
    func testHealthLineWithoutCapacitiesIsPercentageOnly() {
        let line = BatteryFormatter.health(
            snapshot(watts: 0, state: .full, adapter: nil),
            includeCapacities: false,
            locale: posixLocale
        )
        XCTAssertEqual(line, "99.5%")
    }

    // MARK: - Current

    func testCurrentLineShowsSignedAmps() {
        XCTAssertEqual(BatteryFormatter.current(snapshot(amperage: -1850, instant: -1850), locale: posixLocale), "-1.85 A")
        XCTAssertEqual(BatteryFormatter.current(snapshot(amperage: 1500, instant: 1500), locale: posixLocale), "+1.50 A")
        XCTAssertEqual(BatteryFormatter.current(snapshot(amperage: 0, instant: 0), locale: posixLocale), "0.00 A")
    }

    /// The unaveraged reading earns its place only when the load has actually
    /// moved; small gaps are rounding noise between two views of one number.
    func testCurrentLineAddsInstantOnlyWhenItDiffers() {
        XCTAssertEqual(BatteryFormatter.current(snapshot(amperage: -1850, instant: -1900), locale: posixLocale), "-1.85 A")
        XCTAssertEqual(BatteryFormatter.current(snapshot(amperage: -1850, instant: -3200), locale: posixLocale), "-1.85 A, -3.20 A now")
    }

    /// A gauge that reports no instant figure at all must not read as 0 A of
    /// draw sitting next to a real one.
    func testCurrentLineIgnoresAbsentInstantReading() {
        XCTAssertEqual(BatteryFormatter.current(snapshot(amperage: -1850, instant: 0), locale: posixLocale), "-1.85 A")
    }

    // MARK: - Charge line

    /// The gauge's own critical flag, which can fire at a percentage that still
    /// looks comfortable, so the line has to say so.
    func testChargeLineSurfacesCriticalFlag() {
        let critical = snapshot(amperage: -1850, instant: -1850, state: .discharging, atCriticalLevel: true)
        XCTAssertEqual(BatteryFormatter.chargeLine(critical), "6%, on Battery, Critically Low")

        let normal = snapshot(amperage: -1850, instant: -1850, state: .discharging, atCriticalLevel: false)
        XCTAssertEqual(BatteryFormatter.chargeLine(normal), "6%, on Battery")
    }

    /// Title case, as the WhatX family shows status phrases and labels.
    func testChargeLineAndEstimateLabelsAreTitleCase() {
        XCTAssertEqual(BatteryFormatter.chargeLine(snapshot(amperage: 1000, instant: 1000, state: .charging)), "6%, Charging")
        XCTAssertEqual(BatteryFormatter.chargeLine(snapshot(amperage: 0, instant: 0, state: .full)), "6%, Fully Charged")
        XCTAssertEqual(BatteryFormatter.chargeLine(snapshot(amperage: 0, instant: 0, state: .acNoCharge)), "6%, on AC (Not Charging)")
        let charging = snapshot(amperage: 1000, instant: 1000, state: .charging, toFull: 75)
        XCTAssertEqual(BatteryFormatter.chargeLine(charging), "6%, Charging, 1h 15m to Full")
        XCTAssertEqual(BatteryFormatter.timeEstimate(charging)?.label, "Time to Full")
        let draining = snapshot(amperage: -1000, instant: -1000, state: .discharging, toEmpty: 75)
        XCTAssertEqual(BatteryFormatter.chargeLine(draining), "6%, on Battery, 1h 15m Remaining")
        XCTAssertEqual(BatteryFormatter.timeEstimate(draining)?.label, "Time Remaining")
        XCTAssertEqual(BatteryFormatter.percent(nil), "Unknown")
    }

    private func snapshot(
        amperage: Int,
        instant: Int,
        state: ChargingState = .discharging,
        atCriticalLevel: Bool = false,
        toFull: Int? = nil,
        toEmpty: Int? = nil
    ) -> BatterySnapshot {
        BatterySnapshot(
            timestamp: Date(timeIntervalSince1970: 0),
            designCapacitymAh: 6249,
            fullChargeCapacitymAh: 6220,
            healthPercent: 99.5,
            cycleCount: 42,
            designCycleCount: 1000,
            currentChargePercent: 6,
            currentChargemAh: 380,
            chargingState: state,
            timeToFullMinutes: toFull,
            timeToEmptyMinutes: toEmpty,
            atCriticalLevel: atCriticalLevel,
            voltageMillivolts: 13222,
            amperageMilliamps: amperage,
            instantAmperageMilliamps: instant,
            powerWatts: -24.5,
            temperatureCelsius: 30,
            adapter: nil,
            deviceModel: "Mac17,2",
            batterySerial: nil
        )
    }

    // MARK: - Power line

    private func snapshot(watts: Double, state: ChargingState, adapter: AdapterInfo?) -> BatterySnapshot {
        BatterySnapshot(
            timestamp: Date(timeIntervalSince1970: 0),
            designCapacitymAh: 6249,
            fullChargeCapacitymAh: 6220,
            healthPercent: 99.5,
            cycleCount: 42,
            designCycleCount: 1000,
            currentChargePercent: 100,
            currentChargemAh: 6220,
            chargingState: state,
            timeToFullMinutes: nil,
            timeToEmptyMinutes: nil,
            voltageMillivolts: 13222,
            amperageMilliamps: 0,
            powerWatts: watts,
            temperatureCelsius: 30,
            adapter: adapter,
            deviceModel: "Mac17,2",
            batterySerial: nil
        )
    }

    /// A zero reading on AC stays bare: every surface that shows the power
    /// line also shows the charge line, which already says "fully charged" or
    /// "on AC (not charging)", so repeating it here printed the state twice.
    func testPowerLineDoesNotRepeatTheChargeState() {
        let charger = AdapterInfo(watts: 100, name: "pd charger")
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: 0, state: .full, adapter: charger), locale: posixLocale),
            "0.0 W  (100W Charger)"
        )
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: 0, state: .acNoCharge, adapter: charger), locale: posixLocale),
            "0.0 W  (100W Charger)"
        )
    }

    func testPowerLineLeavesRealReadingsAlone() {
        let charger = AdapterInfo(watts: 100, name: "pd charger")
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: 58.2, state: .charging, adapter: charger), locale: posixLocale),
            "+58.2 W  (100W Charger)"
        )
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: -8.5, state: .discharging, adapter: nil), locale: posixLocale),
            "-8.5 W"
        )
    }

    /// Discharging at a rate that rounds to 0.0 W must not claim to be charged:
    /// a real (nonzero) reading stays bare however small it is.
    func testPowerLineDoesNotExplainZeroWhileDischarging() {
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: -0.01, state: .discharging, adapter: nil), locale: posixLocale),
            "-0.0 W"
        )
    }

    /// Exactly zero on a charging or discharging state is the builder's sign
    /// guard rejecting a self-contradicting reading, never a measurement (a
    /// measurement demands a nonzero current). Rendering it as a confident
    /// "+0.0 W" beside a live charger label read as a fault, so it says what
    /// it is. A real near-zero (the test above) is unaffected.
    func testPowerLineNamesARejectedReading() {
        let charger = AdapterInfo(watts: 100, name: "pd charger")
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: 0, state: .charging, adapter: charger), locale: posixLocale),
            "0.0 W, No Reading  (100W Charger)"
        )
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: 0, state: .discharging, adapter: nil), locale: posixLocale),
            "0.0 W, No Reading"
        )
    }

    func testPowerLineHonoursTheReportSeparator() {
        let charger = AdapterInfo(watts: 100, name: "pd charger")
        XCTAssertEqual(
            BatteryFormatter.powerLine(snapshot(watts: 58.2, state: .charging, adapter: charger), adapterSeparator: " ", locale: posixLocale),
            "+58.2 W (100W Charger)"
        )
    }
    func testAbsentTemperatureSaysSoRatherThanPrintingZero() {
        XCTAssertEqual(BatteryFormatter.temperature(Double?.none, locale: posixLocale), "Unknown")
        XCTAssertEqual(BatteryFormatter.temperature(Double?.none, unit: .fahrenheit, locale: posixLocale), "Unknown")
        // A genuine 0.0°C is a reading, and still prints as one.
        XCTAssertEqual(BatteryFormatter.temperature(Double?.some(0), locale: posixLocale), "0.0°C")
    }

}
