import Foundation
import SakinaKit
import Testing

struct PrayerTimeTextTests {
    private let afternoon = Date(timeIntervalSince1970: 1_800_018_420)
    private let cairo = TimeZone(identifier: "Africa/Cairo")!

    private func normalized(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{202F}", with: " ").replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    private func text(_ language: String, _ region: String) -> PrayerTimeText {
        PrayerTimeText(language: language, region: Locale(identifier: region), timeZone: cairo)
    }

    @Test(arguments: [
        ("en", "en_US", "3:07 PM", "3:07"),
        ("en", "en_GB", "15:07", "15:07"),
        ("en", "en_US@hours=h23", "15:07", "15:07"),
        ("en", "en_GB@hours=h12", "3:07 PM", "3:07"),
        ("ar", "ar_EG", "٣:٠٧ م", "٣:٠٧"),
        ("ar", "en_EG", "٣:٠٧ م", "٣:٠٧"),
        ("ar", "en_US", "٣:٠٧ م", "٣:٠٧"),
        ("ar", "ar_AE", "3:07 م", "3:07"),
        ("ar", "ar_EG@hours=h23", "١٥:٠٧", "١٥:٠٧"),
    ])
    func followsTheHourCycle(language: String, region: String, full: String, short: String) {
        let text = text(language, region)
        #expect(normalized(text.time(afternoon)) == full)
        #expect(normalized(text.shortTime(afternoon)) == short)
    }

    @Test(arguments: [
        ("en", "en_US", ["12 AM", "9 AM", "12 PM", "11 PM"]),
        ("en", "en_GB", ["00:00", "09:00", "12:00", "23:00"]),
        ("en", "en_US@hours=h23", ["00:00", "09:00", "12:00", "23:00"]),
        ("ar", "ar_EG", ["١٢ ص", "٩ ص", "١٢ م", "١١ م"]),
        ("ar", "en_US", ["١٢ ص", "٩ ص", "١٢ م", "١١ م"]),
        ("ar", "ar_AE", ["12 ص", "9 ص", "12 م", "11 م"]),
        ("ar", "ar_EG@hours=h23", ["٠٠:٠٠", "٠٩:٠٠", "١٢:٠٠", "٢٣:٠٠"]),
    ])
    func namesTheHoursOfTheDay(language: String, region: String, expected: [String]) {
        let text = text(language, region)
        #expect([0, 9, 12, 23].map { normalized(text.hour($0)) } == expected)
        #expect(Set((0..<24).map(text.hour)).count == 24)
    }

    @Test(arguments: [
        ("en", "en_US", "PM"), ("en", "en_GB", nil), ("ar", "ar_EG", "م"), ("ar", "ar_AE", "م"),
        ("ar", "ar_EG@hours=h23", nil),
    ] as [(String, String, String?)])
    func namesTheHalfOfTheDayOnlyWithTwelveHours(language: String, region: String, period: String?) {
        #expect(text(language, region).period(afternoon) == period)
    }

    @Test func splitsTheDayForAClock() {
        #expect(text("en", "en_US").weekday(afternoon) == "Friday")
        #expect(text("en", "en_US").date(afternoon) == "15 January")
        #expect(text("ar", "ar_EG").weekday(afternoon) == "الجمعة")
        #expect(text("ar", "ar_EG").date(afternoon) == "١٥ يناير")
    }

    @Test func usesTheLocationTimeZone() {
        let tokyo = PrayerTimeText(
            language: "en", region: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "Asia/Tokyo")!
        )
        #expect(tokyo.time(afternoon) == "22:07")
    }

    @Test func writesAPlaceInARecording() {
        #expect([0, 31.9, 673.1, 7384, -1, .nan].map(text("en", "en_US").playbackTime)
            == ["0:00", "0:31", "11:13", "2:03:04", "0:00", "0:00"])
        #expect([31, 673, 7384].map(text("ar", "ar_EG").playbackTime) == ["٠:٣١", "١١:١٣", "٢:٠٣:٠٤"])
        #expect(text("ar", "ar_AE").playbackTime(31) == "0:31")
    }

    @Test(arguments: [
        ("en", "en_US", "Friday 15 January", "1:10", "0:01"),
        ("en", "en_GB", "Friday 15 January", "1:10", "0:01"),
        ("ar", "ar_EG", "الجمعة ١٥ يناير", "١:١٠", "٠:٠١"),
        ("ar", "ar_AE", "الجمعة 15 يناير", "1:10", "0:01"),
        ("ar", "en_US", "الجمعة ١٥ يناير", "١:١٠", "٠:٠١"),
    ])
    func writesADayAndTheTimeLeft(language: String, region: String, day: String, left: String, last: String) {
        let text = text(language, region)
        #expect(text.day(afternoon) == day)
        #expect(text.timeLeft(4200) == left)
        #expect(text.timeLeft(4141) == left)
        #expect(text.timeLeft(1) == last)
    }

    @Test func roundsTheTimeLeftUpToTheMinute() {
        #expect([3541, 3600, 3601, 86340, 0, -5].map(text("en", "en_US").timeLeft)
            == ["1:00", "1:00", "1:01", "23:59", "0:00", "0:00"])
    }

    @Test(arguments: [
        ("en", "en_US", ["0:00", "0:00", "0:01", "1:15", "12:05"], ["30 minutes", "1 hour", "2 hours, 30 minutes"]),
        ("ar", "ar_EG", ["٠:٠٠", "٠:٠٠", "٠:٠١", "١:١٥", "١٢:٠٥"], ["٣٠ دقيقة", "ساعة", "ساعتان و٣٠ دقيقة"]),
        ("ar", "ar_AE", ["0:00", "0:00", "0:01", "1:15", "12:05"], ["30 دقيقة", "ساعة", "ساعتان و30 دقيقة"]),
    ])
    func writesTimeSpentAndLengths(language: String, region: String, spent: [String], lengths: [String]) {
        let text = text(language, region)
        #expect([-5, 59, 119, 4559, 43500].map(text.timeSpent) == spent)
        #expect([30, 60, 150].map(text.length) == lengths)
    }

    @Test(arguments: [
        ("en", ["F", "S", "S", "M", "T", "W", "T"], "Thursday"), ("ar", ["ج", "س", "ح", "ن", "ث", "ر", "خ"], "الخميس"),
    ])
    func namesTheDaysOfTheWeek(language: String, letters: [String], today: String) {
        let text = PrayerTimeText(
            language: language, region: Locale(identifier: "ar_EG"), timeZone: TimeZone(identifier: "Pacific/Kiritimati")!
        )
        let thursday = Date(timeIntervalSince1970: 1_798_106_400)
        let days = WorshipClock(scheduler: nil, timeZone: cairo).lastDays(7, at: thursday)
        #expect(days.last?.id == "2026-12-24")
        #expect(days.map(text.weekdayLetter) == letters)
        #expect(days.last.map(text.weekday) == today)
    }

    @Test(arguments: ["Pacific/Kiritimati", "Pacific/Pago_Pago", "Africa/Cairo"])
    func namesTheDateOfADay(timeZone: String) {
        func date(_ language: String, _ seconds: TimeInterval) -> String {
            let day = WorshipClock(scheduler: nil, timeZone: .gmt).day(at: Date(timeIntervalSince1970: seconds))
            return PrayerTimeText(
                language: language, region: Locale(identifier: "ar_EG"), timeZone: TimeZone(identifier: timeZone)!
            ).day(day)
        }
        #expect(date("en", 1_798_113_600) == "Thursday 24 December")
        #expect(date("ar", 1_798_113_600) == "الخميس ٢٤ ديسمبر")
        #expect(date("en", 1_777_032_000) == "Friday 24 April")
    }

    @Test func countsDown() {
        #expect(text("en", "en_US").countdown(6130) == "01:42:10")
        #expect(text("en", "en_US").countdown(0.4) == "00:00:01")
        #expect(text("en", "en_US").countdown(-5) == "00:00:00")
        #expect(text("ar", "ar_EG").countdown(6130) == "٠١:٤٢:١٠")
    }

    @Test(arguments: [
        (1450, "24:10", "٢٤:١٠"), (3723, "1:02:03", "١:٠٢:٠٣"), (3599.2, "1:00:00", "١:٠٠:٠٠"),
        (3599, "59:59", "٥٩:٥٩"), (65, "1:05", "١:٠٥"), (0.4, "0:01", "٠:٠١"), (-5, "0:00", "٠:٠٠"),
    ])
    func shortCountdownInBothLanguages(interval: TimeInterval, english: String, arabic: String) {
        #expect(text("en", "en_US").shortCountdown(interval) == english)
        #expect(text("ar", "ar_EG").shortCountdown(interval) == arabic)
    }

    @Test(arguments: [
        ("en", "en_US", "604", "1200"),
        ("en", "ar_EG", "604", "1200"),
        ("ar", "ar_EG", "٦٠٤", "١٢٠٠"),
        ("ar", "en_US", "٦٠٤", "١٢٠٠"),
        ("ar", "ar_AE", "604", "1200"),
    ])
    func writesPlainNumbers(language: String, region: String, page: String, large: String) {
        let text = text(language, region)
        #expect(text.number(604) == page)
        #expect(text.number(1200) == large)
    }

    @Test(arguments: [
        ("ar", "ar_EG", "أحمد ٣/ ٤٠٦ و ٤٠٧"),
        ("ar", "en_US", "أحمد ٣/ ٤٠٦ و ٤٠٧"),
        ("ar", "ar_AE", "أحمد 3/ 406 و 407"),
        ("en", "ar_EG", "أحمد 3/ 406 و 407"),
    ])
    func writesTheDigitsOfAText(language: String, region: String, expected: String) {
        #expect(text(language, region).digits(in: "أحمد 3/ 406 و 407") == expected)
    }

    @Test func leavesTheRestOfATextAlone() {
        let arabic = text("ar", "ar_EG")
        #expect(arabic.digits(in: "الطبراني") == "الطبراني")
        #expect(arabic.digits(in: "") == "")
        #expect(arabic.digits(in: "007") == "٠٠٧")
    }

    @Test(arguments: [
        (-5, nil, nil),
        (59, nil, nil),
        (60, "1 min", "١ د"),
        (3599, "59 min", "٥٩ د"),
        (7199, "1 hr", "١ س"),
        (86399, "23 hr", "٢٣ س"),
        (86400 * 3 - 1, "2 days", "يومان"),
    ] as [(TimeInterval, String?, String?)])
    func ageInItsLargestWholeUnit(interval: TimeInterval, english: String?, arabic: String?) {
        #expect(text("en", "en_US").age(interval).map(normalized) == english)
        #expect(text("ar", "ar_EG").age(interval).map(normalized) == arabic)
    }
}
