import Foundation
import Testing
@testable import SakinaKit

struct HijriDateTests {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    private func marchFirst() throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = riyadh
        return try #require(calendar.date(from: DateComponents(year: 2025, month: 3, day: 1, hour: 12)))
    }

    @Test func testRamadan1446Start() throws {
        let result = HijriDate.components(for: try marchFirst(), timeZone: riyadh)
        #expect(result == (1446, 9, 1))
    }

    @Test func testDayOffset() throws {
        let result = HijriDate.components(for: try marchFirst(), timeZone: riyadh, dayOffset: -1)
        #expect(result.year == 1446)
        #expect(result.month == 8)
        #expect(result.day >= 29)
    }

    @Test func testArabicString() throws {
        let result = HijriDate.string(for: try marchFirst(), timeZone: riyadh, locale: Locale(identifier: "ar"))
        #expect(result.contains("رمضان"))
        #expect(result.contains("1446") || result.contains("١٤٤٦"))
    }

    @Test(arguments: [
        ("en_US", "1 Ramadan 1446 AH"),
        ("ar_EG", "١ رمضان ١٤٤٦ هـ"),
    ])
    func testStringPutsDayFirst(locale: String, expected: String) throws {
        let result = HijriDate.string(
            for: try marchFirst(), timeZone: riyadh, locale: Locale(identifier: locale)
        )
        #expect(result == expected)
    }

    @Test func testArabicStringAppliesDayOffset() throws {
        let result = HijriDate.string(
            for: try marchFirst(), timeZone: riyadh, locale: Locale(identifier: "ar"), dayOffset: -1
        )
        #expect(result.contains("شعبان"))
    }

    @Test(arguments: ["Asia/Riyadh", "Pacific/Kiritimati", "Pacific/Pago_Pago"])
    func aDayHasTheDateOfItsNoon(timeZone: String) throws {
        let day = WorshipDay(id: "2025-03-01")
        let timeZone = try #require(TimeZone(identifier: timeZone))
        let locale = Locale(identifier: "en_US")
        #expect(HijriDate.string(for: day, timeZone: timeZone, locale: locale) == "1 Ramadan 1446 AH")
        #expect(HijriDate.string(for: day, timeZone: timeZone, locale: locale, dayOffset: 1) == "2 Ramadan 1446 AH")
    }

    @Test(arguments: [("en", "15 Rajab 1448", "Rajab 1448"), ("ar_EG", "١٥ رجب ١٤٤٨", "رجب ١٤٤٨")])
    func leavesTheEraOutForAClock(locale: String, short: String, monthYear: String) {
        let date = CairoSky.date(12)
        func written(_ format: HijriDate.Format) -> String {
            HijriDate.string(for: date, timeZone: CairoSky.zone, locale: Locale(identifier: locale), format: format)
        }
        #expect(written(.short) == short)
        #expect(written(.monthYear) == monthYear)
    }

    @Test func worshipDayGivesTheSameDateInEveryFormat() throws {
        let cairo = try #require(TimeZone(identifier: "Africa/Cairo"))
        let day = WorshipDay(id: "2026-12-24")
        #expect(HijriDate.components(for: day, timeZone: cairo) == (1448, 7, 15))
        #expect(HijriDate.components(for: day, timeZone: cairo, dayOffset: 1) == (1448, 7, 16))
        let short = HijriDate.string(for: day, timeZone: cairo, locale: Locale(identifier: "en_US"), format: .short)
        #expect(short == "15 Rajab 1448")
    }
}
