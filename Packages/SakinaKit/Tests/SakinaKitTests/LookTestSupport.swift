import Foundation
import SakinaKit
import Testing

enum CairoSky {
    static let zone = TimeZone(identifier: "Africa/Cairo")!
    static let scheduler = PrayerScheduler(
        location: PrayerLocation(
            latitude: 30.0444, longitude: 31.2357,
            timeZoneID: "Africa/Cairo", countryCode: "EG", displayName: "Cairo"
        ),
        settings: PrayerSettings(preset: .egypt)
    )
    static let clock = WorshipClock(scheduler: scheduler, timeZone: zone)

    static func date(day: Int = 24, _ hour: Int, _ minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    static func day() throws -> SkyDay {
        try #require(clock.skyDay(at: date(12)))
    }

    static func times(_ prayer: SakinaPrayer, in day: SkyDay) throws -> Date {
        try #require(day.times[prayer])
    }

    static func minutes(of day: SkyDay) throws -> [Date] {
        let fajr = try times(.fajr, in: day)
        return stride(from: 0, through: day.nextFajr.timeIntervalSince(fajr), by: 60).map(fajr.addingTimeInterval)
    }
}

extension RGB {
    func distance(to other: RGB) -> Double {
        max(abs(red - other.red), abs(green - other.green), abs(blue - other.blue))
    }
}
