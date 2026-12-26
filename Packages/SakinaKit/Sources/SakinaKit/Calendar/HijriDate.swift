import Foundation

public enum HijriDate {
    public enum Format: String, Sendable {
        case full = "d MMMM y G"
        case short = "d MMMM y"
        case monthYear = "MMMM y"
    }

    public static func components(
        for date: Date,
        timeZone: TimeZone,
        dayOffset: Int = 0
    ) -> (year: Int, month: Int, day: Int) {
        let parts = calendar(in: timeZone).dateComponents(
            [.year, .month, .day],
            from: shifted(date, by: dayOffset, in: timeZone)
        )
        return (parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    public static func string(
        for date: Date,
        timeZone: TimeZone,
        locale: Locale,
        dayOffset: Int = 0,
        format: Format = .full
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar(in: timeZone)
        formatter.timeZone = timeZone
        formatter.dateFormat = format.rawValue
        return formatter.string(from: shifted(date, by: dayOffset, in: timeZone))
    }

    public static func string(
        for day: WorshipDay,
        timeZone: TimeZone,
        locale: Locale,
        dayOffset: Int = 0,
        format: Format = .full
    ) -> String {
        string(
            for: noon(of: day, in: timeZone), timeZone: timeZone, locale: locale, dayOffset: dayOffset, format: format
        )
    }

    public static func components(
        for day: WorshipDay,
        timeZone: TimeZone,
        dayOffset: Int = 0
    ) -> (year: Int, month: Int, day: Int) {
        components(for: noon(of: day, in: timeZone), timeZone: timeZone, dayOffset: dayOffset)
    }

    private static func noon(of day: WorshipDay, in timeZone: TimeZone) -> Date {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        return CivilDay(id: day.id).date(atMinute: 720, in: gregorian)
    }

    private static func calendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.timeZone = timeZone
        return calendar
    }

    private static func shifted(_ date: Date, by days: Int, in timeZone: TimeZone) -> Date {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        return gregorian.date(byAdding: .day, value: days, to: date) ?? date
    }
}
