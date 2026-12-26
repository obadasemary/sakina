import Foundation
import SakinaKit
import Testing

struct ClockGeometryTests {
    @Test func handsAtQuarterToThree() {
        for hour in [2, 14] {
            let hands = ClockGeometry.hands(hour: hour, minute: 45)
            #expect(hands.hour == 82.5)
            #expect(hands.minute == 270)
        }
        #expect(ClockGeometry.hands(hour: 12, minute: 0).hour == 0)
    }

    @Test(arguments: [(12, 0, 0.0), (18, 0, 90), (0, 0, 180), (6, 0, 270), (11, 59, 359.75)] as [(Int, Int, Double)])
    func noonIsOnTopOfTheAstrolabe(hour: Int, minute: Int, angle: Double) {
        #expect(ClockGeometry.dayAngle(hour: hour, minute: minute) == angle)
    }

    @Test func sunRunsFromSunriseToMaghrib() throws {
        let day = try CairoSky.day()
        let sunrise = try CairoSky.times(.sunrise, in: day)
        let maghrib = try CairoSky.times(.maghrib, in: day)
        #expect(ClockGeometry.sun(at: sunrise, in: day) == (true, 0))
        let middle = ClockGeometry.sun(at: sunrise + maghrib.timeIntervalSince(sunrise) / 2, in: day)
        #expect(middle.isDay)
        #expect(abs(middle.progress - 0.5) < 0.0001)
        #expect(ClockGeometry.sun(at: maghrib - 60, in: day).progress > 0.99)
        let after = ClockGeometry.sun(at: maghrib + 60, in: day)
        #expect(!after.isDay)
        #expect(after.progress > 0 && after.progress < 0.01)
    }

    @Test func moonRunsFromMaghribToTheNextSunrise() throws {
        let day = try CairoSky.day()
        let maghrib = try CairoSky.times(.maghrib, in: day)
        var previous = -1.0
        for minute in stride(from: 0, to: day.nextSunrise.timeIntervalSince(maghrib) / 60, by: 1) {
            let now = maghrib + minute * 60
            let sun = ClockGeometry.sun(at: now, in: try #require(CairoSky.clock.skyDay(at: now)))
            #expect(!sun.isDay)
            #expect(sun.progress > previous)
            #expect(sun.progress - previous < 0.01 || minute == 0)
            previous = sun.progress
        }
        #expect(previous > 0.99)
        let next = try #require(CairoSky.clock.skyDay(at: day.nextSunrise))
        #expect(ClockGeometry.sun(at: day.nextSunrise, in: next) == (true, 0))
    }

    @Test(arguments: [(0, 0, 11, 0.0), (12, 0, 11, 0), (15, 11, 2, 11.0 / 60), (1, 0, 0, 0), (13, 30, 0, 0.5)] as [(Int, Int, Int, Double)])
    func beadsCountTheHoursThatPassed(hour: Int, minute: Int, done: Int, current: Double) {
        #expect(ClockGeometry.beads(hour: hour, minute: minute) == (done, current))
    }

    @Test func moonPhases() {
        #expect(ClockGeometry.moonPhase(hijriDay: 1) == 0)
        #expect(abs(ClockGeometry.moonPhase(hijriDay: 15) - 0.474) < 0.001)
        #expect(ClockGeometry.moonPhase(hijriDay: 30) < 1)
    }

    @Test func onlyThreeClocksNeedPrayerTimes() {
        #expect(ClockStyle.allCases.count == 11)
        #expect(ClockStyle.allCases.filter(\.needsPrayerTimes) == [.horizon, .astrolabe, .untilPrayer])
    }
}
