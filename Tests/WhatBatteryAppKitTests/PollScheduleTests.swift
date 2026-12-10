import XCTest
@testable import WhatBatteryAppKit

/// A test clock: records each requested sleep and throws (as a cancelled
/// Task.sleep does) once `limit` sleeps have been taken.
private final class FakeClock {
    var sleeps: [Duration] = []
    let limit: Int
    init(limit: Int) { self.limit = limit }
    func sleep(_ d: Duration) async throws {
        sleeps.append(d)
        if sleeps.count >= limit { throw CancellationError() }
    }
}

@MainActor
final class PollScheduleTests: XCTestCase {
    func testRunsAtOnceAndOnEachIntervalWhileVisible() async {
        let clock = FakeClock(limit: 3)
        var runs = 0
        await PollSchedule.run(visible: true, every: .seconds(5), sleep: clock.sleep, onPause: nil) { runs += 1 }
        XCTAssertEqual(runs, 3)
        XCTAssertEqual(clock.sleeps, [.seconds(5), .seconds(5), .seconds(5)])
    }

    func testFirstRunHappensBeforeAnySleep() async {
        let clock = FakeClock(limit: 1)
        var sleepsAtFirstRun: Int?
        await PollSchedule.run(visible: true, every: .seconds(60), sleep: clock.sleep, onPause: nil) {
            if sleepsAtFirstRun == nil { sleepsAtFirstRun = clock.sleeps.count }
        }
        XCTAssertEqual(sleepsAtFirstRun, 0)
    }

    func testRunsNothingWhileHidden() async {
        let clock = FakeClock(limit: 3)
        var runs = 0
        await PollSchedule.run(visible: false, every: .seconds(5), sleep: clock.sleep, onPause: nil) { runs += 1 }
        XCTAssertEqual(runs, 0)
        XCTAssertEqual(clock.sleeps, [])
    }

    func testRunsAtOnceOnBecomingVisible() async {
        // Hidden then visible is two task starts with two keys.
        XCTAssertNotEqual(PollTaskKey(visible: false, id: 0), PollTaskKey(visible: true, id: 0))
        let clock = FakeClock(limit: 1)
        var runs = 0
        await PollSchedule.run(visible: false, every: .seconds(5), sleep: clock.sleep, onPause: nil) { runs += 1 }
        await PollSchedule.run(visible: true, every: .seconds(5), sleep: clock.sleep, onPause: nil) { runs += 1 }
        XCTAssertEqual(runs, 1)
    }

    func testIdChangeRestartsOnlyWhileVisible() {
        XCTAssertNotEqual(PollTaskKey(visible: true, id: "week"), PollTaskKey(visible: true, id: "month"))
        XCTAssertEqual(PollTaskKey(visible: false, id: "week"), PollTaskKey(visible: false, id: "month"))
    }

    func testOnPauseRunsOnEachHiddenStart() async {
        let clock = FakeClock(limit: 1)
        var pauses = 0
        for _ in 0..<2 {
            await PollSchedule.run(visible: false, every: .seconds(4), sleep: clock.sleep, onPause: { pauses += 1 }) {}
        }
        await PollSchedule.run(visible: true, every: .seconds(4), sleep: clock.sleep, onPause: { pauses += 1 }) {}
        XCTAssertEqual(pauses, 2)
    }
}
