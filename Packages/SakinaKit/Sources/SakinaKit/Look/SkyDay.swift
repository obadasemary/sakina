import Foundation

public struct SkyColors: Equatable, Sendable {
    public let top: RGB
    public let bottom: RGB
    public let accent: RGB

    static let fajr = SkyColors(0x0D1638, 0x3A3A6E, 0xA9B6F5)
    static let sunrise = SkyColors(0x1F2F5C, 0x8A5560, 0xF2B48C)
    static let morning = SkyColors(0x143A63, 0x2E6A8E, 0xF0CE85)
    static let dhuhr = SkyColors(0x0F4470, 0x2A6F97, 0x8FD0F0)
    static let asr = SkyColors(0x26426A, 0x8A6237, 0xF2C169)
    static let maghrib = SkyColors(0x2A2452, 0x9A4A3F, 0xF59A78)
    static let isha = SkyColors(0x0D1130, 0x2A2458, 0xBBAEF5)
    static let night = SkyColors(0x070B1C, 0x141B3D, 0xAEB4F0)

    private init(_ top: UInt32, _ bottom: UInt32, _ accent: UInt32) {
        self.init(top: RGB(hex: top), bottom: RGB(hex: bottom), accent: RGB(hex: accent))
    }

    init(top: RGB, bottom: RGB, accent: RGB) {
        self.top = top
        self.bottom = bottom
        self.accent = accent
    }

    func mixed(with other: SkyColors, _ amount: Double) -> SkyColors {
        SkyColors(
            top: top.mixed(with: other.top, amount),
            bottom: bottom.mixed(with: other.bottom, amount),
            accent: accent.mixed(with: other.accent, amount)
        )
    }
}

public struct SkyDay: Equatable, Sendable {
    private struct Key: Equatable, Sendable {
        let time: Date
        let colors: SkyColors
    }

    private static let morningShare = 0.43

    public let times: [SakinaPrayer: Date]
    public let nextFajr: Date
    public let nextSunrise: Date
    public let previousMaghrib: Date
    let fajr: Date
    let sunrise: Date
    let maghrib: Date
    private let isha: Date
    private let keys: [Key]

    public init?(times day: DayPrayerTimes, next: DayPrayerTimes, previous: DayPrayerTimes) {
        guard let previousMaghrib = previous.times[.maghrib],
              let fajr = day.times[.fajr], let sunrise = day.times[.sunrise], let dhuhr = day.times[.dhuhr],
              let asr = day.times[.asr], let maghrib = day.times[.maghrib], let isha = day.times[.isha],
              let nextFajr = next.times[.fajr], let nextSunrise = next.times[.sunrise]
        else { return nil }
        let moments = [previousMaghrib, fajr, sunrise, dhuhr, asr, maghrib, isha, nextFajr, nextSunrise]
        guard zip(moments, moments.dropFirst()).allSatisfy({ $0 < $1 }) else { return nil }

        times = day.times
        self.previousMaghrib = previousMaghrib
        self.fajr = fajr
        self.sunrise = sunrise
        self.maghrib = maghrib
        self.isha = isha
        self.nextFajr = nextFajr
        self.nextSunrise = nextSunrise
        keys = [
            Key(time: fajr, colors: .fajr),
            Key(time: sunrise, colors: .sunrise),
            Key(time: sunrise + dhuhr.timeIntervalSince(sunrise) * Self.morningShare, colors: .morning),
            Key(time: dhuhr, colors: .dhuhr),
            Key(time: asr, colors: .asr),
            Key(time: maghrib, colors: .maghrib),
            Key(time: isha, colors: .isha),
            Key(time: isha + nextFajr.timeIntervalSince(isha) / 2, colors: .night),
            Key(time: nextFajr, colors: .fajr),
        ]
    }

    public func contains(_ now: Date) -> Bool {
        fajr <= now && now < nextFajr
    }

    public func colors(at now: Date) -> SkyColors {
        for (key, following) in zip(keys, keys.dropFirst()) where now < following.time {
            return key.colors.mixed(
                with: following.colors, now.share(from: key.time, to: following.time)
            )
        }
        return .fajr
    }

    public func horizon(at now: Date) -> Double {
        now < nextFajr ? now.share(from: fajr, to: isha) : 0
    }

    public func position(of prayer: SakinaPrayer) -> Double {
        times[prayer].map { $0.share(from: fajr, to: isha) } ?? 0
    }
}

extension Date {
    func share(from start: Date, to end: Date) -> Double {
        min(max(timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
    }
}

extension WorshipClock {
    public func skyDay(at now: Date) -> SkyDay? {
        guard let scheduler else { return nil }
        let days = (-2...2).map { scheduler.times(onDayOf: now, addingDays: $0) }
        return (1...3).lazy
            .compactMap { SkyDay(times: days[$0], next: days[$0 + 1], previous: days[$0 - 1]) }
            .first { $0.contains(now) }
    }
}
