import Foundation
import SakinaKit
import Testing

struct SkyDayTests {
    private static let order: [SakinaPrayer] = [.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha]

    private func times(day: Int, _ moments: [(Int, Int)?]) -> DayPrayerTimes {
        var times: [SakinaPrayer: Date] = [:]
        for (prayer, moment) in zip(Self.order, moments) {
            times[prayer] = moment.map { CairoSky.date(day: day, $0.0, $0.1) }
        }
        return DayPrayerTimes(day: DateComponents(year: 2026, month: 12, day: day), times: times)
    }

    private func usual(day: Int) -> DayPrayerTimes {
        times(day: day, [(5, 16), (6, 48), (11, 55), (14, 46), (17, 1), (18, 24)])
    }

    @Test func keyMomentsHaveTheirExactColors() throws {
        let day = try CairoSky.day()
        let sunrise = try CairoSky.times(.sunrise, in: day)
        let dhuhr = try CairoSky.times(.dhuhr, in: day)
        let isha = try CairoSky.times(.isha, in: day)
        let rows: [(Date, UInt32, UInt32, UInt32)] = [
            (try CairoSky.times(.fajr, in: day), 0x0D1638, 0x3A3A6E, 0xA9B6F5),
            (sunrise, 0x1F2F5C, 0x8A5560, 0xF2B48C),
            (sunrise + dhuhr.timeIntervalSince(sunrise) * 0.43, 0x143A63, 0x2E6A8E, 0xF0CE85),
            (dhuhr, 0x0F4470, 0x2A6F97, 0x8FD0F0),
            (try CairoSky.times(.asr, in: day), 0x26426A, 0x8A6237, 0xF2C169),
            (try CairoSky.times(.maghrib, in: day), 0x2A2452, 0x9A4A3F, 0xF59A78),
            (isha, 0x0D1130, 0x2A2458, 0xBBAEF5),
            (isha + day.nextFajr.timeIntervalSince(isha) / 2, 0x070B1C, 0x141B3D, 0xAEB4F0),
        ]
        for (moment, top, bottom, accent) in rows {
            let colors = day.colors(at: moment)
            #expect(colors.top.distance(to: RGB(hex: top)) < 0.0001)
            #expect(colors.bottom.distance(to: RGB(hex: bottom)) < 0.0001)
            #expect(colors.accent.distance(to: RGB(hex: accent)) < 0.0001)
        }
    }

    @Test func colorsNeverJumpBetweenTwoMinutes() throws {
        let day = try CairoSky.day()
        let colors = try CairoSky.minutes(of: day).map(day.colors)
        for (before, after) in zip(colors, colors.dropFirst()) {
            #expect(before.top.distance(to: after.top) < 0.05)
            #expect(before.bottom.distance(to: after.bottom) < 0.05)
            #expect(before.accent.distance(to: after.accent) < 0.05)
        }
    }

    @Test func horizonStartsAtFajrAndRestsAfterIsha() throws {
        let day = try CairoSky.day()
        let fajr = try CairoSky.times(.fajr, in: day)
        let isha = try CairoSky.times(.isha, in: day)
        #expect(day.horizon(at: fajr) == 0)
        #expect(abs(day.horizon(at: fajr + isha.timeIntervalSince(fajr) / 2) - 0.5) < 0.0001)
        #expect(day.horizon(at: isha) == 1)
        #expect(day.horizon(at: CairoSky.date(day: 25, 0, 30)) == 1)
        #expect(day.horizon(at: day.nextFajr) == 0)
        #expect(day.position(of: .fajr) == 0)
        #expect(day.position(of: .isha) == 1)
        #expect(day.position(of: .dhuhr) == day.horizon(at: try CairoSky.times(.dhuhr, in: day)))
    }

    @Test func theDayRunsFromFajrToFajr() throws {
        let fajr = try CairoSky.times(.fajr, in: CairoSky.day())
        #expect(CairoSky.clock.skyDay(at: fajr)?.times[.fajr] == fajr)
        #expect(CairoSky.clock.skyDay(at: CairoSky.date(day: 25, 0, 30))?.times[.fajr] == fajr)
        #expect(CairoSky.clock.skyDay(at: fajr - 1)?.nextFajr == fajr)
    }

    @Test func ishaAfterMidnightStillWorks() throws {
        var late = usual(day: 24).times
        late[.isha] = CairoSky.date(day: 25, 0, 40)
        let day = try #require(SkyDay(
            times: DayPrayerTimes(day: DateComponents(year: 2026, month: 12, day: 24), times: late),
            next: usual(day: 25), previous: usual(day: 23)
        ))
        #expect(day.horizon(at: CairoSky.date(day: 25, 0, 20)) < 1)
        #expect(day.horizon(at: CairoSky.date(day: 25, 0, 40)) == 1)
        #expect(day.colors(at: CairoSky.date(day: 25, 0, 40)).accent.distance(to: RGB(hex: 0xBBAEF5)) < 0.0001)
    }

    @Test func missingOrCrossedTimesGiveNoSkyDay() {
        let noAsr = times(day: 24, [(5, 16), (6, 48), (11, 55), nil, (17, 1), (18, 24)])
        let lateAsr = times(day: 24, [(5, 16), (6, 48), (11, 55), (17, 5), (17, 1), (18, 24)])
        let sameTime = times(day: 24, [(5, 16), (6, 48), (11, 55), (17, 1), (17, 1), (18, 24)])
        let empty = DayPrayerTimes(day: DateComponents(), times: [:])
        #expect(SkyDay(times: usual(day: 24), next: usual(day: 25), previous: usual(day: 23)) != nil)
        for day in [noAsr, lateAsr, sameTime] {
            #expect(SkyDay(times: day, next: usual(day: 25), previous: usual(day: 23)) == nil)
        }
        let isha = times(day: 24, [(5, 16), (6, 48), (11, 55), (14, 46), (17, 1), (29, 30)])
        #expect(SkyDay(times: isha, next: usual(day: 25), previous: usual(day: 23)) == nil)
        let lateFajr = times(day: 25, [(6, 50), (6, 48), (11, 55), (14, 46), (17, 1), (18, 24)])
        #expect(SkyDay(times: usual(day: 24), next: lateFajr, previous: usual(day: 23)) == nil)
        let lateMaghrib = times(day: 23, [(5, 16), (6, 48), (11, 55), (14, 46), (29, 30), (18, 24)])
        #expect(SkyDay(times: usual(day: 24), next: usual(day: 25), previous: lateMaghrib) == nil)
        #expect(SkyDay(times: usual(day: 24), next: empty, previous: usual(day: 23)) == nil)
        #expect(SkyDay(times: usual(day: 24), next: usual(day: 25), previous: empty) == nil)
    }

    @Test func withoutALocationThereIsNoSkyDay() {
        #expect(WorshipClock(scheduler: nil, timeZone: CairoSky.zone).skyDay(at: CairoSky.date(12)) == nil)
    }

    @Test(arguments: [(59.9139, 10.7522, 1), (69.6492, 18.9553, 0.5)] as [(Double, Double, Double)])
    func theFarNorthNeverRunsBackwards(
        latitude: Double, longitude: Double, share: Double
    ) throws {
        let clock = WorshipClock(
            scheduler: PrayerScheduler(
                location: PrayerLocation(
                    latitude: latitude, longitude: longitude, timeZoneID: "Europe/Oslo", countryCode: "NO",
                    displayName: "North"
                ),
                settings: PrayerSettings(preset: .muslimWorldLeague)
            ),
            timeZone: try #require(TimeZone(identifier: "Europe/Oslo"))
        )
        let start = CairoSky.date(day: 1, 0)
        var found = 0
        let hours = stride(from: 0, to: 24 * 365, by: 7)
        for hour in hours {
            let now = start.addingTimeInterval(Double(hour) * 3600)
            guard let day = clock.skyDay(at: now) else { continue }
            found += 1
            #expect(day.contains(now))
            #expect((0...1).contains(day.horizon(at: now)))
        }
        #expect(Double(found) >= Double(Array(hours).count) * share)
    }
}
