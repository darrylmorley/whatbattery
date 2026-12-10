import XCTest
import Combine
import CoreBluetooth
@testable import WhatBatteryAppKit

@MainActor
final class BluetoothPermissionTests: XCTestCase {
    private var state: CBManagerAuthorization = .notDetermined
    private var made = 0
    private var promptable = true

    private func make() -> BluetoothPermission {
        BluetoothPermission(
            readAuthorization: { [unowned self] in state },
            canPrompt: { [unowned self] in promptable },
            makeManager: { [unowned self] _ in made += 1; return NSObject() }
        )
    }

    func testRefreshNeverMakesAManager() {
        let p = make()
        for s in [CBManagerAuthorization.notDetermined, .allowedAlways, .denied, .restricted] {
            state = s
            p.refresh()
            XCTAssertEqual(p.authorization, s)
        }
        XCTAssertEqual(made, 0)
    }

    func testRequestWhenUndecidedMakesOneManager() {
        let p = make()
        p.request()
        p.request()
        XCTAssertEqual(made, 1)
        XCTAssertNotNil(p.manager)
    }

    func testRequestDoesNothingWhenDecidedOrUnpromptable() {
        for s in [CBManagerAuthorization.allowedAlways, .denied, .restricted] {
            state = s
            make().request()
        }
        state = .notDetermined
        promptable = false
        make().request()
        XCTAssertEqual(made, 0)
    }

    func testAnswerPublishesAndReleasesManager() {
        let p = make()
        p.request()
        state = .allowedAlways
        p.refresh() // what centralManagerDidUpdateState does
        XCTAssertEqual(p.authorization, .allowedAlways)
        XCTAssertNil(p.manager)
    }

    func testBecameGrantedFiresOnGrantNotOnSubscribe() {
        let p = make()
        var fired = 0
        let c = p.becameGranted.sink { fired += 1 }
        XCTAssertEqual(fired, 0)
        state = .allowedAlways
        p.refresh()
        XCTAssertEqual(fired, 1)
        c.cancel()

        // Already granted at subscription: no emission.
        var again = 0
        let c2 = p.becameGranted.sink { again += 1 }
        p.refresh()
        XCTAssertEqual(again, 0)
        c2.cancel()
    }

    /// Property: emissions equal transitions into .allowedAlways after the
    /// first value, over seeded random state sequences.
    func testBecameGrantedCountsTransitions() {
        let all: [CBManagerAuthorization] = [.notDetermined, .allowedAlways, .denied, .restricted]
        var rng = SeededRNG(seed: 42)
        for _ in 0..<200 {
            let length = Int.random(in: 0...20, using: &rng)
            let seq = (0..<length).map { _ in all.randomElement(using: &rng)! }
            let subject = PassthroughSubject<CBManagerAuthorization, Never>()
            var fired = 0
            let c = BluetoothPermission.grants(from: subject.eraseToAnyPublisher()).sink { fired += 1 }
            seq.forEach(subject.send)
            c.cancel()

            var expected = 0
            var prev: CBManagerAuthorization?
            for s in seq where s != prev {
                if prev != nil, s == .allowedAlways { expected += 1 }
                prev = s
            }
            XCTAssertEqual(fired, expected, "\(seq.map(\.rawValue))")
        }
    }
}

private struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
