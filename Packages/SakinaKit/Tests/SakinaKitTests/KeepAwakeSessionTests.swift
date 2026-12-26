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
        #expect(session.end(at: end.addingTimeInterval(-1), on: .battery(percent: 80, isPluggedIn: false)) == nil)
        #expect(session.end(at: end, on: .battery(percent: 80, isPluggedIn: false)) == .timeUp)
        #expect(session.timeLeft(at: start) == seconds)
        #expect(session.timeLeft(at: start.addingTimeInterval(600)) == seconds - 600)
    }

    @Test func untilStoppedHasNoEnd() {
        let session = KeepAwakeSession(length: .untilStopped, startedAt: start)
        let muchLater = start.addingTimeInterval(30 * 86_400)
        #expect(session.endsAt == nil)
        #expect(session.timeLeft(at: muchLater) == nil)
        #expect(session.end(at: muchLater, on: .battery(percent: 80, isPluggedIn: false)) == nil)
        #expect(session.end(at: muchLater, on: .battery(percent: 19, isPluggedIn: false)) == .lowBattery)
    }

    @Test func endsUnderTwentyPercentWithoutACharger() {
        let session = KeepAwakeSession(length: .hour, startedAt: start)
        #expect(session.end(at: start, on: .battery(percent: 20, isPluggedIn: false)) == nil)
        #expect(session.end(at: start, on: .battery(percent: 19, isPluggedIn: false)) == .lowBattery)
        #expect(session.end(at: start, on: .battery(percent: 19, isPluggedIn: true)) == nil)
    }

    @Test func cannotStartUnderTwentyPercentWithoutACharger() {
        #expect(KeepAwakeSession.canStart(on: .battery(percent: 20, isPluggedIn: false)))
        #expect(!KeepAwakeSession.canStart(on: .battery(percent: 19, isPluggedIn: false)))
        #expect(KeepAwakeSession.canStart(on: .battery(percent: 19, isPluggedIn: true)))
    }

    @Test func aMacWithoutABatteryNeverEndsForPower() {
        let session = KeepAwakeSession(length: .untilStopped, startedAt: start)
        #expect(session.end(at: start, on: .noBattery) == nil)
        #expect(KeepAwakeSession.canStart(on: .noBattery))
    }

    @Test func afterSleepingPastTheEndItIsOver() {
        let session = KeepAwakeSession(length: .halfHour, startedAt: start)
        let wake = start.addingTimeInterval(8 * 3600)
        #expect(session.end(at: wake, on: .battery(percent: 80, isPluggedIn: false)) == .timeUp)
        #expect(session.timeLeft(at: wake) == 0)
    }

    @Test func timeUpWinsOverLowBattery() {
        let session = KeepAwakeSession(length: .halfHour, startedAt: start)
        let end = start.addingTimeInterval(1800)
        #expect(session.end(at: end, on: .battery(percent: 19, isPluggedIn: false)) == .timeUp)
    }

    @Test func aReadingIsToldApartFromAMacWithoutABattery() {
        let battery = BatteryUse(percent: 80, cycles: nil, isPluggedIn: true)
        #expect(PowerState(battery: battery, hasBattery: true) == .battery(percent: 80, isPluggedIn: true))
        #expect(PowerState(battery: battery, hasBattery: false) == .battery(percent: 80, isPluggedIn: true))
        #expect(PowerState(battery: nil, hasBattery: true) == .unread)
        #expect(PowerState(battery: nil, hasBattery: false) == .noBattery)
    }

    @Test func anUnreadBatteryCannotStart() {
        #expect(!KeepAwakeSession.canStart(on: .unread))
    }

    @Test func onlyASecondFailedReadingEndsIt() {
        let session = KeepAwakeSession(length: .halfHour, startedAt: start)
        #expect(session.end(at: start, on: .unread) == nil)
        #expect(session.end(at: start, on: .unread, isSecondReading: true) == .lowBattery)
        #expect(session.end(at: start, on: .noBattery, isSecondReading: true) == nil)
        #expect(session.end(at: start.addingTimeInterval(1800), on: .unread) == .timeUp)
    }

    @Test func aClockSetBackNeverMakesItLonger() {
        let session = KeepAwakeSession(length: .hour, startedAt: start)
        let earlier = start.addingTimeInterval(-7200), later = start.addingTimeInterval(600)
        #expect(session.renewed(at: earlier).timeLeft(at: earlier) == 3600)
        #expect(session.renewed(at: later) == session)
        let open = KeepAwakeSession(length: .untilStopped, startedAt: start)
        #expect(open.renewed(at: earlier) == open)
    }
}
