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
}
