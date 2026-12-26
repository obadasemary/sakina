import Foundation

public struct PrayerTimeText: Sendable {
    public static let secondsPerHour: TimeInterval = 3600

    public let locale: Locale
    private let timeZone: TimeZone

    public init(language: String, region: Locale, timeZone: TimeZone) {
        var components = Locale.Components(identifier: language)
        components.region = region.region
        components.hourCycle = region.hourCycle
        if components.languageComponents.languageCode == .arabic, !Self.usesArabic(region.region) {
            components.numberingSystem = Locale.NumberingSystem("arab")
        }
        locale = Locale(components: components)
        self.timeZone = timeZone
    }

    public func time(_ date: Date) -> String {
        date.formatted(style.hour(.defaultDigits(amPM: .abbreviated)).minute())
    }

    public func shortTime(_ date: Date) -> String {
        date.formatted(Date.VerbatimFormatStyle(
            format: usesTwelveHours
                ? "\(hour: .defaultDigits(clock: .twelveHour, hourCycle: .oneBased)):\(minute: .twoDigits)"
                : "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
            locale: locale,
            timeZone: timeZone,
            calendar: Calendar(identifier: .gregorian)
        ))
    }

    public func period(_ date: Date) -> String? {
        guard usesTwelveHours else { return nil }
        return written(date, "a")
    }

    public func weekday(_ date: Date) -> String {
        written(date, "EEEE")
    }

    public func date(_ date: Date) -> String {
        written(date, "d MMMM")
    }

    public func hour(_ hour: Int) -> String {
        let style = Date.FormatStyle(locale: locale, timeZone: .gmt)
        let date = Date(timeIntervalSinceReferenceDate: TimeInterval(hour * 60 * 60))
        return date.formatted(
            usesTwelveHours ? style.hour(.defaultDigits(amPM: .abbreviated)) : style.hour().minute()
        )
    }

    public func day(_ date: Date) -> String {
        written(date, "EEEE d MMMM")
    }

    public func day(_ day: WorshipDay) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return self.day(CivilDay(id: day.id).start(in: calendar))
    }

    public func timeLeft(_ interval: TimeInterval) -> String {
        Duration.seconds(max(0, (interval / 60).rounded(.up)) * 60)
            .formatted(.time(pattern: .hourMinute).locale(locale))
    }

    public func timeSpent(_ seconds: Int) -> String {
        timeLeft(TimeInterval(seconds / 60 * 60))
    }

    public func length(minutes: Int) -> String {
        Duration.seconds(minutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .wide).locale(locale))
    }

    public func age(_ interval: TimeInterval) -> String? {
        let units: [TimeInterval] = [86400, Self.secondsPerHour, 60]
        guard let unit = units.first(where: { interval >= $0 }) else { return nil }
        return Duration.seconds((interval / unit).rounded(.down) * unit)
            .formatted(
                .units(allowed: [.days, .hours, .minutes], width: .abbreviated, maximumUnitCount: 1).locale(locale)
            )
    }

    public func weekday(_ day: WorshipDay) -> String {
        weekday(day, .wide)
    }

    public func weekdayLetter(_ day: WorshipDay) -> String {
        weekday(day, .narrow)
    }

    public func countdown(_ interval: TimeInterval) -> String {
        Duration.seconds(max(0, interval.rounded(.up)))
            .formatted(.time(pattern: .hourMinuteSecond(padHourToLength: 2)).locale(locale))
    }

    public func playbackTime(_ place: TimeInterval) -> String {
        let seconds = place.isFinite ? max(0, place.rounded(.down)) : 0
        return Duration.seconds(seconds)
            .formatted(.time(pattern: seconds < Self.secondsPerHour ? .minuteSecond : .hourMinuteSecond).locale(locale))
    }

    public func shortCountdown(_ interval: TimeInterval) -> String {
        playbackTime(interval.rounded(.up))
    }

    public func number(_ value: Int) -> String {
        value.formatted(.number.grouping(.never).locale(locale))
    }

    public func digits(in text: String) -> String {
        text.map { character in
            character.isASCII ? character.wholeNumberValue.map(number) ?? String(character) : String(character)
        }
        .joined()
    }

    private func weekday(_ day: WorshipDay, _ width: Date.FormatStyle.Symbol.Weekday) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return CivilDay(id: day.id).start(in: calendar)
            .formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: .gmt).weekday(width))
    }

    private func written(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        return formatter.string(from: date)
    }

    private static func usesArabic(_ region: Locale.Region?) -> Bool {
        guard let region else { return false }
        return Locale.availableIdentifiers.contains("ar_\(region.identifier)")
    }

    private var usesTwelveHours: Bool {
        [.oneToTwelve, .zeroToEleven].contains(locale.hourCycle)
    }

    private var style: Date.FormatStyle {
        Date.FormatStyle(locale: locale, timeZone: timeZone)
    }
}
