import Foundation
import Testing
@testable import SakinaKit

struct PlannedTaskTests {
    @Test(arguments: ["Africa/Cairo", "America/New_York"])
    func elevenStaysElevenInAnotherTimeZone(zone: String) throws {
        let calendar = try calendar(in: zone)
        let start = task(on: "2027-01-15", at: 11 * 60).interval(in: calendar).start
        #expect(clock(start, in: calendar) == "2027-01-15 11:00")
        #expect(CivilDay(of: start, in: calendar) == CivilDay(id: "2027-01-15"))
    }

    @Test func aTaskMayEndAfterMidnight() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let interval = task(on: "2027-01-15", at: 23 * 60 + 30, for: 90).interval(in: calendar)
        #expect(clock(interval.start, in: calendar) == "2027-01-15 23:30")
        #expect(clock(interval.end, in: calendar) == "2027-01-16 01:00")
    }

    @Test(arguments: [("Africa/Cairo", "2027-04-30"), ("America/New_York", "2027-11-07")])
    func elevenStaysElevenOnClockChangeDays(zone: String, day: String) throws {
        let calendar = try calendar(in: zone)
        let length = try #require(calendar.dateInterval(of: .day, for: CivilDay(id: day).start(in: calendar))).duration
        try #require(length != 86400)
        let start = task(on: day, at: 11 * 60).interval(in: calendar).start
        #expect(clock(start, in: calendar) == "\(day) 11:00")
    }

    @Test func aTaskOnAClockChangeKeepsItsLength() throws {
        let calendar = try calendar(in: "America/New_York")
        let interval = task(on: "2027-03-14", at: 2 * 60 + 30).interval(in: calendar)
        #expect(clock(interval.start, in: calendar) == "2027-03-14 03:30")
        #expect(interval.duration == 3600)
    }

    @Test func aNegativeLengthCountsAsNone() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let task = task(on: "2027-01-15", at: 11 * 60, for: -5)
        let interval = task.interval(in: calendar)
        #expect(interval.duration == 0)
        #expect(!task.isRunning(at: interval.start, in: calendar))
    }

    @Test func runningIncludesTheStartAndNotTheEnd() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let task = task(on: "2027-01-15", at: 11 * 60)
        let interval = task.interval(in: calendar)
        #expect(!task.isRunning(at: interval.start.addingTimeInterval(-1), in: calendar))
        #expect(task.isRunning(at: interval.start, in: calendar))
        #expect(task.isRunning(at: interval.end.addingTimeInterval(-1), in: calendar))
        #expect(!task.isRunning(at: interval.end, in: calendar))
    }

    @Test func aDoneTaskIsNotRunning() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        var task = task(on: "2027-01-15", at: 11 * 60)
        task.isDone = true
        #expect(!task.isRunning(at: task.interval(in: calendar).start, in: calendar))
    }

    @Test(arguments: [
        ("2026-12-31", 1, "2027-01-01"), ("2027-03-01", -1, "2027-02-28"),
        ("2028-02-28", 1, "2028-02-29"), ("2027-04-29", 2, "2027-05-01"), ("2027-01-15", 0, "2027-01-15"),
    ])
    func daysCrossMonthsAndYears(day: String, days: Int, expected: String) {
        #expect(CivilDay(id: day).adding(days) == CivilDay(id: expected))
    }

    @Test func aDayStartsAtOneWhenTheClocksSkipMidnight() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let day = CivilDay(id: "2027-04-30")
        #expect(clock(day.start(in: calendar), in: calendar) == "2027-04-30 01:00")
        #expect(CivilDay(of: day.start(in: calendar), in: calendar) == day)
    }

    @Test(arguments: [Calendar.Identifier.islamicUmmAlQura, .buddhist])
    func daysAreGregorianInEveryCalendar(identifier: Calendar.Identifier) throws {
        let gregorian = try calendar(in: "Africa/Cairo")
        var other = Calendar(identifier: identifier)
        other.timeZone = gregorian.timeZone
        other.locale = Locale(identifier: "ar_EG")
        let task = task(on: "2027-01-15", at: 11 * 60)
        #expect(CivilDay(of: task.interval(in: gregorian).start, in: other).id == "2027-01-15")
        #expect(task.interval(in: other) == task.interval(in: gregorian))
        #expect(task.day.start(in: other) == task.day.start(in: gregorian))
    }

    private func task(on day: String, at startMinute: Int, for minutes: Int = 60) -> PlannedTask {
        PlannedTask(
            id: UUID(), name: "Report", day: CivilDay(id: day),
            startMinute: startMinute, minutes: minutes, isDone: false
        )
    }
}

func calendar(in zone: String) throws -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: zone))
    return calendar
}

private func clock(_ date: Date, in calendar: Calendar) -> String {
    let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    return String(
        format: "%04d-%02d-%02d %02d:%02d",
        parts.year ?? 0, parts.month ?? 0, parts.day ?? 0, parts.hour ?? 0, parts.minute ?? 0
    )
}
