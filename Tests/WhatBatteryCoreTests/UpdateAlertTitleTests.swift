import XCTest
@testable import WhatBatteryCore

/// Alert, banner and notification titles are title case (family rule 20),
/// even when they hold a subject and a verb.
final class UpdateAlertTitleTests: XCTestCase {
    func testUpdateAvailableTitle() {
        XCTAssertEqual(AppInfo.updateAvailableTitle("1.2.0"), "WhatBattery 1.2.0 Is Available")
    }

    func testUpToDateTitle() {
        XCTAssertEqual(AppInfo.upToDateTitle, "You're Up to Date")
    }

    func testCheckFailedTitle() {
        XCTAssertEqual(AppInfo.checkFailedTitle, "Couldn't Check for Updates")
    }
}
