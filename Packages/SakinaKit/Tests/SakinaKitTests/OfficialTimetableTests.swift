import Foundation
import SakinaKit
import Testing

struct OfficialTimetableTests {
    private struct Entry: Decodable {
        let city: String
        let lat: Double
        let lon: Double
        let tz: String
        let country: String
        let date: String
        let times: [String: String]
    }

    private static let unvalidatedCountries: Set<String> = ["KW"]

    private func fixtures() throws -> [Entry] {
        let url = try #require(Bundle.module.url(
            forResource: "official-timetables", withExtension: "json", subdirectory: "Fixtures"
        ))
        return try JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))
    }

    @Test func testFixturesCoverEveryValidatedCountry() throws {
        let covered = Set(try fixtures().map(\.country))
        #expect(covered == Set(["EG", "SA", "KW", "JO", "DZ", "TR"]).subtracting(Self.unvalidatedCountries))
    }

    @Test func testMatchesOfficialTimetables() throws {
        for entry in try fixtures() {
            let location = PrayerLocation(
                latitude: entry.lat, longitude: entry.lon,
                timeZoneID: entry.tz, countryCode: entry.country, displayName: entry.city
            )
            let parts = entry.date.split(separator: "-").compactMap { Int($0) }
            try #require(parts.count == 3)
            let day = DateComponents(year: parts[0], month: parts[1], day: parts[2])
            let settings = PrayerSettings(preset: .forCountry(entry.country))
            let result = PrayerCalculator.times(on: day, at: location, settings: settings)

            let timeZone = try #require(TimeZone(identifier: entry.tz))
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = timeZone
            formatter.dateFormat = "yyyy-MM-dd HH:mm"

            for prayer in SakinaPrayer.allCases {
                let theirs = try #require(entry.times[prayer.rawValue])
                let official = try #require(formatter.date(from: "\(entry.date) \(theirs)"))
                let ours = try #require(result.times[prayer])
                let delta = ours.timeIntervalSince(official)
                #expect(
                    abs(delta) <= 60,
                    "\(entry.city) \(entry.date) \(prayer.rawValue): ours \(formatter.string(from: ours).suffix(5)), official \(theirs), delta \(Int(delta)) s"
                )
            }
        }
    }
}
