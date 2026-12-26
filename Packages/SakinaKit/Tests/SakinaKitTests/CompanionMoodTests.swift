import Foundation
import SakinaKit
import Testing

struct CompanionMoodTests {
    private func plan(_ presence: CompanionPresence = .always) throws -> CompanionPlan {
        CompanionPlan(day: try CairoSky.day(), presence: presence)
    }

    @Test func brightensTenMinutesBeforeEachPrayer() throws {
        let day = try CairoSky.day()
        let plan = try plan()
        for prayer in SakinaPrayer.allCases where prayer != .sunrise {
            let time = try CairoSky.times(prayer, in: day)
            if prayer != .fajr {
                #expect(plan.mood(at: time - 601, isDhikrShowing: false) == .resting)
                #expect(plan.mood(at: time - 600, isDhikrShowing: false) == .beforePrayer)
                #expect(plan.mood(at: time - 1, isDhikrShowing: false) == .beforePrayer)
            }
            #expect(plan.mood(at: time, isDhikrShowing: false) == .resting)
        }
        let sunrise = try CairoSky.times(.sunrise, in: day)
        #expect(plan.mood(at: sunrise - 60, isDhikrShowing: false) == .resting)
    }

    @Test func sleepsTwoHoursAfterIshaUntilFajr() throws {
        let day = try CairoSky.day()
        let plan = try plan()
        let isha = try CairoSky.times(.isha, in: day)
        #expect(plan.mood(at: isha + 7199, isDhikrShowing: false) == .resting)
        #expect(plan.mood(at: isha + 7200, isDhikrShowing: false) == .asleep)
        #expect(plan.mood(at: day.nextFajr - 601, isDhikrShowing: false) == .asleep)
        #expect(plan.mood(at: day.nextFajr - 600, isDhikrShowing: false) == .beforePrayer)
        #expect(plan.mood(at: day.nextFajr, isDhikrShowing: false) == .resting)
    }

    @Test func dhikrWinsOverOtherMoods() throws {
        let day = try CairoSky.day()
        let plan = try plan()
        let maghrib = try CairoSky.times(.maghrib, in: day)
        for moment in [maghrib - 60, maghrib + 60, day.nextFajr - 3600] {
            #expect(plan.mood(at: moment, isDhikrShowing: true) == .withDhikr)
        }
    }

    @Test func whenNeededAppearsOnlyThen() throws {
        let day = try CairoSky.day()
        let plan = try plan(.whenNeeded)
        let maghrib = try CairoSky.times(.maghrib, in: day)
        #expect(plan.mood(at: maghrib - 60, isDhikrShowing: false) == .beforePrayer)
        #expect(plan.mood(at: maghrib, isDhikrShowing: false) == nil)
        #expect(plan.mood(at: day.nextFajr - 3600, isDhikrShowing: false) == nil)
        #expect(plan.mood(at: maghrib, isDhikrShowing: true) == .withDhikr)
    }

    @Test func neverIsAlwaysNil() throws {
        let day = try CairoSky.day()
        let plan = try plan(.never)
        let maghrib = try CairoSky.times(.maghrib, in: day)
        #expect(plan.mood(at: maghrib - 60, isDhikrShowing: true) == nil)
        #expect(plan.nextChange(after: maghrib) == nil)
    }

    @Test func withoutALocationItRests() {
        let plan = CompanionPlan(day: nil, presence: .always)
        #expect(plan.mood(at: CairoSky.date(3), isDhikrShowing: false) == .resting)
        #expect(plan.mood(at: CairoSky.date(3), isDhikrShowing: true) == .withDhikr)
        #expect(plan.nextChange(after: CairoSky.date(3)) == nil)
    }

    @Test func nextChangeFindsEveryBoundary() throws {
        let day = try CairoSky.day()
        let plan = try plan()
        let isha = try CairoSky.times(.isha, in: day)
        let prayers = try [.dhuhr, .asr, .maghrib, .isha].map { try CairoSky.times($0, in: day) }
        let expected = prayers.flatMap { [$0 - 600, $0] } + [isha + 7200, day.nextFajr - 600, day.nextFajr]
        var found: [Date] = []
        var now = try CairoSky.times(.fajr, in: day)
        while let next = plan.nextChange(after: now) {
            #expect(plan.mood(at: next, isDhikrShowing: false) != plan.mood(at: next - 1, isDhikrShowing: false))
            found.append(next)
            now = next
        }
        #expect(found == expected)
    }
}
