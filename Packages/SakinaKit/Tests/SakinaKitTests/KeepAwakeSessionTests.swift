import Foundation
import Testing
import SakinaKit

struct KeepAwakeSessionTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test(arguments: [(KeepAwakeLength.halfHour, 1800.0), (.hour, 3600), (.twoHours, 7200)])
    func endsWhenItsTimeIsUp(length: KeepAwakeLength, seconds: Double) {
        let session = KeepAwakeSession(length: length, startedAt: start)
        let end = start.addingTimeInterval(seconds)
        #expect(session.length == length)
        #expect(session.endsAt == end)
        #expect(session.end(at: end.addingTimeInterval(-1), batteryPercent: 80, isPluggedIn: false) == nil)
        #expect(session.end(at: end, batteryPercent: 80, isPluggedIn: false) == .timeUp)
        #expect(session.timeLeft(at: start) == seconds)
        #expect(session.timeLeft(at: start.addingTimeInterval(600)) == seconds - 600)
    }

    @Test func untilStoppedHasNoEnd() {
        let session = KeepAwakeSession(length: .untilStopped, startedAt: start)
        let muchLater = start.addingTimeInterval(30 * 86_400)
        #expect(session.endsAt == nil)
        #expect(session.timeLeft(at: muchLater) == nil)
        #expect(session.end(at: muchLater, batteryPercent: 80, isPluggedIn: false) == nil)
        #expect(session.end(at: muchLater, batteryPercent: 19, isPluggedIn: false) == .lowBattery)
    }

    @Test func endsUnderTwentyPercentWithoutACharger() {
        let session = KeepAwakeSession(length: .hour, startedAt: start)
        #expect(session.end(at: start, batteryPercent: 20, isPluggedIn: false) == nil)
        #expect(session.end(at: start, batteryPercent: 19, isPluggedIn: false) == .lowBattery)
        #expect(session.end(at: start, batteryPercent: 19, isPluggedIn: true) == nil)
    }

    @Test func cannotStartUnderTwentyPercentWithoutACharger() {
        #expect(KeepAwakeSession.canStart(batteryPercent: 20, isPluggedIn: false))
        #expect(!KeepAwakeSession.canStart(batteryPercent: 19, isPluggedIn: false))
        #expect(KeepAwakeSession.canStart(batteryPercent: 19, isPluggedIn: true))
    }

    @Test func aMacWithoutABatteryNeverEndsForPower() {
        let session = KeepAwakeSession(length: .untilStopped, startedAt: start)
        #expect(session.end(at: start, batteryPercent: nil, isPluggedIn: false) == nil)
        #expect(KeepAwakeSession.canStart(batteryPercent: nil, isPluggedIn: false))
    }

    @Test func afterSleepingPastTheEndItIsOver() {
        let session = KeepAwakeSession(length: .halfHour, startedAt: start)
        let wake = start.addingTimeInterval(8 * 3600)
        #expect(session.end(at: wake, batteryPercent: 80, isPluggedIn: false) == .timeUp)
        #expect(session.timeLeft(at: wake) == 0)
    }

    @Test func timeUpWinsOverLowBattery() {
        let session = KeepAwakeSession(length: .halfHour, startedAt: start)
        let end = start.addingTimeInterval(1800)
        #expect(session.end(at: end, batteryPercent: 19, isPluggedIn: false) == .timeUp)
    }
}
