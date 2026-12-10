import XCTest
import CoreBluetooth
@testable import WhatBatteryAppKit

final class BluetoothAccessNoticeTests: XCTestCase {
    func testGrantedShowsNothing() {
        let n = BluetoothAccessNotice(.allowedAlways)
        XCTAssertEqual(n, .none)
        XCTAssertNil(n.message)
        XCTAssertFalse(n.showsAllowButton)
        XCTAssertFalse(n.showsSettingsButton)
    }

    func testUndecidedOffersAllow() {
        let n = BluetoothAccessNotice(.notDetermined)
        XCTAssertEqual(n, .undecided)
        XCTAssertTrue(n.message!.hasPrefix("Allow Bluetooth access"))
        XCTAssertTrue(n.showsAllowButton)
        XCTAssertFalse(n.showsSettingsButton)
    }

    func testDeniedOffersSettings() {
        let n = BluetoothAccessNotice(.denied)
        XCTAssertEqual(n, .denied)
        XCTAssertTrue(n.message!.hasPrefix("Bluetooth access is off"))
        XCTAssertFalse(n.showsAllowButton)
        XCTAssertTrue(n.showsSettingsButton)
    }

    func testRestrictedHasNoButton() {
        let n = BluetoothAccessNotice(.restricted)
        XCTAssertEqual(n, .restricted)
        XCTAssertTrue(n.message!.contains("administrator"))
        XCTAssertFalse(n.showsAllowButton)
        XCTAssertFalse(n.showsSettingsButton)
    }

    func testInvariantsAcrossEveryCase() {
        for n in BluetoothAccessNotice.allCases {
            if n.showsSettingsButton { XCTAssertEqual(n, .denied) }
            if n.showsAllowButton { XCTAssertEqual(n, .undecided) }
            XCTAssertEqual(n.message == nil, n == .none)
            XCTAssertFalse(n.showsAllowButton && n.showsSettingsButton)
        }
    }

    func testSettingsURL() {
        XCTAssertEqual(
            BluetoothAccessNotice.settingsURL.absoluteString,
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth"
        )
    }
}
