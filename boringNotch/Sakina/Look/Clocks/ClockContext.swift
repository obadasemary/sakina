import Defaults
import Foundation
import SakinaKit

struct ClockContext {
    let now: Date
    let time: String
    let hour: String
    let minute: String
    let period: String?
    let hourValue: Int
    let minuteValue: Int
    let weekday: String
    let gregorian: String
    let hijri: String
    let hijriDay: Int
    let hijriDayText: String
    let hijriMonthYear: String
    let city: String?
    let makkahTime: String
    let makkahPeriod: String?
    let day: SkyDay?
    let next: PrayerEvent?
    let calendar: Calendar
    let prayerText: PrayerTimeText
    let isRTL: Bool

    @MainActor
    init(services: WorshipServices, day: SkyDay?, now: Date, macTimeZone: TimeZone = .current) {
        func text(in timeZone: TimeZone) -> PrayerTimeText {
            PrayerTimeText(language: CityCatalog.language, region: .current, timeZone: timeZone)
        }
        let macText = text(in: macTimeZone)
        let makkahText = text(in: TimeZone(identifier: "Asia/Riyadh") ?? .gmt)
        let prayerText = services.timeText
        let offset = Defaults[.hijriDayOffset]
        let worshipDay = services.clock.day(at: now)
        func hijri(_ format: HijriDate.Format) -> String {
            HijriDate.string(
                for: worshipDay, timeZone: services.timeZone, locale: prayerText.locale, dayOffset: offset, format: format
            )
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = macTimeZone

        self.now = now
        self.day = day
        self.calendar = calendar
        self.prayerText = prayerText
        time = macText.shortTime(now)
        let parts = time.split(separator: ":").map(String.init)
        hour = parts.first ?? time
        minute = parts.last ?? ""
        period = macText.period(now)
        hourValue = calendar.component(.hour, from: now)
        minuteValue = calendar.component(.minute, from: now)
        weekday = macText.weekday(now)
        gregorian = macText.date(now)
        self.hijri = hijri(.short)
        hijriMonthYear = hijri(.monthYear)
        hijriDay = HijriDate.components(for: worshipDay, timeZone: services.timeZone, dayOffset: offset).day
        hijriDayText = prayerText.number(hijriDay)
        makkahTime = makkahText.shortTime(now)
        makkahPeriod = makkahText.period(now)
        let isInCity = services.timeZone.secondsFromGMT(for: now) == macTimeZone.secondsFromGMT(for: now)
        city = isInCity ? services.configuration.map { CityCatalog.name(for: $0.location) } : nil
        next = services.configuration?.scheduler.next(after: now)
        isRTL = Locale.Language(identifier: CityCatalog.language).characterDirection == .rightToLeft
    }

    var timeWithPeriod: String {
        period.map { "\(time) \($0)" } ?? time
    }

    var makkahTimeWithPeriod: String {
        makkahPeriod.map { "\(makkahTime) \($0)" } ?? makkahTime
    }

    var makkahName: String {
        String(localized: "clock.makkahCity", defaultValue: "Makkah")
    }

    var placeName: String {
        city ?? String(localized: "clock.here", defaultValue: "Here")
    }

    var untilTitle: String? {
        next.map { String(localized: "clock.until", defaultValue: "Until \($0.prayer.title)") }
    }

    var minutesLeft: Int? {
        next.map { Int(($0.time.timeIntervalSince(now) / 60).rounded(.up)) }
    }

    func angle(of date: Date) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return ClockGeometry.dayAngle(hour: parts.hour ?? 0, minute: parts.minute ?? 0)
    }
}
