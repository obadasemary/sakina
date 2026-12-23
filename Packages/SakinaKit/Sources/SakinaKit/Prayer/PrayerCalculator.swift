import Adhan
import Foundation

public enum SakinaPrayer: String, CaseIterable, Codable, Sendable {
    case fajr, sunrise, dhuhr, asr, maghrib, isha
}

public struct PrayerSettings: Codable, Equatable, Sendable {
    public var preset: PrayerMethodPreset
    public var hanafiAsr: Bool
    public var offsetsMinutes: [SakinaPrayer: Int]

    public init(
        preset: PrayerMethodPreset = .muslimWorldLeague,
        hanafiAsr: Bool = false,
        offsetsMinutes: [SakinaPrayer: Int] = [:]
    ) {
        self.preset = preset
        self.hanafiAsr = hanafiAsr
        self.offsetsMinutes = offsetsMinutes
    }
}

public struct PrayerLocation: Codable, Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public var timeZoneID: String
    public var countryCode: String?
    public var displayName: String

    public init(
        latitude: Double,
        longitude: Double,
        timeZoneID: String,
        countryCode: String?,
        displayName: String
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneID = timeZoneID
        self.countryCode = countryCode
        self.displayName = displayName
    }
}

public struct DayPrayerTimes: Equatable, Sendable {
    public let day: DateComponents
    public let times: [SakinaPrayer: Date]

    public init(day: DateComponents, times: [SakinaPrayer: Date]) {
        self.day = day
        self.times = times
    }
}

public enum PrayerCalculator {
    public static func times(
        on day: DateComponents,
        at location: PrayerLocation,
        settings: PrayerSettings
    ) -> DayPrayerTimes {
        let coordinates = Coordinates(latitude: location.latitude, longitude: location.longitude)

        var parameters = settings.preset.parameters
        parameters.madhab = settings.hanafiAsr ? .hanafi : .shafi
        parameters.highLatitudeRule = HighLatitudeRule.recommended(for: coordinates)
        if settings.preset == .saudi, isRamadan(day, at: location) {
            parameters.ishaInterval += 30
        }
        parameters.adjustments = PrayerAdjustments(
            fajr: settings.offsetsMinutes[.fajr] ?? 0,
            sunrise: settings.offsetsMinutes[.sunrise] ?? 0,
            dhuhr: settings.offsetsMinutes[.dhuhr] ?? 0,
            asr: settings.offsetsMinutes[.asr] ?? 0,
            maghrib: settings.offsetsMinutes[.maghrib] ?? 0,
            isha: settings.offsetsMinutes[.isha] ?? 0
        )

        guard
            let solarDay = solarDay(for: day, at: location),
            let prayers = PrayerTimes(coordinates: coordinates, date: solarDay, calculationParameters: parameters)
        else {
            return DayPrayerTimes(day: day, times: [:])
        }

        return DayPrayerTimes(day: day, times: [
            .fajr: prayers.fajr,
            .sunrise: prayers.sunrise,
            .dhuhr: prayers.dhuhr,
            .asr: prayers.asr,
            .maghrib: prayers.maghrib,
            .isha: prayers.isha,
        ])
    }

    private static func isRamadan(_ day: DateComponents, at location: PrayerLocation) -> Bool {
        guard let noon = localNoon(of: day, at: location) else { return false }
        return HijriDate.components(for: noon, timeZone: timeZone(of: location)).month == 9
    }

    private static func timeZone(of location: PrayerLocation) -> TimeZone {
        TimeZone(identifier: location.timeZoneID) ?? .gmt
    }

    private static func localNoon(of day: DateComponents, at location: PrayerLocation) -> Date? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = timeZone(of: location)
        return local.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))
    }

    private static func solarDay(for day: DateComponents, at location: PrayerLocation) -> DateComponents? {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt

        guard let localNoon = localNoon(of: day, at: location) else { return nil }
        let meanSolarNoon = localNoon.addingTimeInterval(location.longitude / 15 * 3600)
        return utc.dateComponents([.year, .month, .day], from: meanSolarNoon)
    }
}
