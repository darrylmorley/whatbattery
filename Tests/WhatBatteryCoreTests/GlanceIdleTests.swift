import XCTest
@testable import WhatBatteryCore

final class GlanceIdleTests: XCTestCase {
    private func snapshot(watts: Double, temp: Double?, adapter: AdapterInfo?) -> BatterySnapshot {
        BatterySnapshot(
            timestamp: Date(timeIntervalSince1970: 0),
            designCapacitymAh: 5000,
            fullChargeCapacitymAh: 4500,
            healthPercent: 90,
            cycleCount: 10,
            designCycleCount: 1000,
            currentChargePercent: 80,
            currentChargemAh: 4000,
            chargingState: .discharging,
            timeToFullMinutes: nil,
            timeToEmptyMinutes: nil,
            voltageMillivolts: 12000,
            amperageMilliamps: -1000,
            powerWatts: watts,
            temperatureCelsius: temp,
            adapter: adapter,
            deviceModel: "Mac",
            batterySerial: nil
        )
    }

    func testTemperatureIsIdleOnlyWithoutAReading() {
        XCTAssertTrue(GlanceIdle.temperature(snapshot(watts: -5, temp: nil, adapter: nil)))
        XCTAssertFalse(GlanceIdle.temperature(snapshot(watts: -5, temp: 28.7, adapter: nil)))
        // A real 0 °C reading is a reading, not an absence.
        XCTAssertFalse(GlanceIdle.temperature(snapshot(watts: -5, temp: 0, adapter: nil)))
    }

    func testPowerIsIdleWhenNothingFlowsAndNoChargerIsAttached() {
        XCTAssertTrue(GlanceIdle.power(snapshot(watts: 0, temp: 25, adapter: nil)))
    }

    func testPowerIsNotIdleWhileDrawingOrOnACharger() {
        XCTAssertFalse(GlanceIdle.power(snapshot(watts: -6.2, temp: 25, adapter: nil)))
        XCTAssertFalse(GlanceIdle.power(snapshot(watts: 12, temp: 25, adapter: nil)))
        // Fully charged on a charger reads 0.0 W but names the charger.
        XCTAssertFalse(GlanceIdle.power(snapshot(watts: 0, temp: 25, adapter: AdapterInfo(watts: 96, name: "96W"))))
    }
}
