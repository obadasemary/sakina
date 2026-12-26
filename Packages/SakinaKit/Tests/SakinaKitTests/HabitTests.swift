import Foundation
@testable import SakinaKit
import Testing

struct HabitTests {
    private let today = WorshipDay(id: "2027-03-20")

    private func days(_ offsets: some Sequence<Int>) -> Set<WorshipDay> {
        Set(offsets.map { today.adding($0) })
    }

    private func history(_ offsets: some Sequence<Int>, addedOn start: Int = -100) -> HabitHistory {
        HabitHistory(marked: days(offsets), addedOn: today.adding(start), today: today)
    }

    private func date(_ text: String) throws -> Date {
        try Date(text + ":00+02:00", strategy: .iso8601)
    }

    private func clock(located: Bool) throws -> WorshipClock {
        let zone = try #require(TimeZone(identifier: "Africa/Cairo"))
        let scheduler = PrayerScheduler(
            location: PrayerLocation(
                latitude: 30.0444, longitude: 31.2357,
                timeZoneID: "Africa/Cairo", countryCode: "EG", displayName: "Cairo"
            ),
            settings: PrayerSettings(preset: .egypt)
        )
        return WorshipClock(scheduler: located ? scheduler : nil, timeZone: zone)
    }

    @Test func theColorsKeepTheirNamesAndOrder() {
        #expect(HabitColor.allCases.map(\.rawValue) == [
            "blue", "orange", "green", "purple", "teal", "yellow", "pink", "indigo",
        ])
    }

    @Test func aStreakEndsTodayOrYesterday() {
        #expect(history([-2, -1]).currentStreak == 2)
        #expect(history([-2, -1, 0]).currentStreak == 3)
        #expect(history([-2]).currentStreak == 0)
        #expect(history([-2, 0]).currentStreak == 1)
    }

    @Test func markedAtHalfPastMidnightCountsForTheEndingDay() throws {
        let clock = try clock(located: true)
        let evening = try clock.day(at: date("2027-01-14T21:00"))
        let late = try clock.day(at: date("2027-01-15T00:30"))
        let morning = try clock.day(at: date("2027-01-15T09:00"))
        #expect(late == evening)
        let marked: Set = [evening.adding(-2), evening.adding(-1), late]
        let start = evening.adding(-10)
        #expect(HabitHistory(marked: marked, addedOn: start, today: late).currentStreak == 3)
        #expect(HabitHistory(marked: marked, addedOn: start, today: morning).currentStreak == 3)
        #expect(HabitHistory(marked: marked.union([morning]), addedOn: start, today: morning).currentStreak == 4)
    }

    @Test func withoutALocationTheDayChangesAtMidnight() throws {
        let clock = try clock(located: false)
        let evening = try clock.day(at: date("2027-01-14T23:59"))
        let late = try clock.day(at: date("2027-01-15T00:30"))
        let start = evening.adding(-10)
        #expect(late == evening.adding(1))
        #expect(HabitHistory(marked: [evening], addedOn: start, today: late).currentStreak == 1)
        #expect(HabitHistory(marked: [evening, late], addedOn: start, today: late).currentStreak == 2)
        #expect(HabitHistory(marked: [late], addedOn: start, today: late).cell(on: evening) == .notDone)
    }

    @Test func daysBeforeTheStartNeverBreakAStreak() {
        let marked = history([-3, -1, 0], addedOn: 0)
        #expect(marked.currentStreak == 3)
        #expect(marked.longestStreak == 3)
        let open = history([-40, -3], addedOn: 0)
        #expect(open.currentStreak == 2)
        #expect(open.longestStreak == 2)
    }

    @Test func aHabitAddedYesterdayJoinsItsEarlierMarks() {
        #expect(history([-3, -1], addedOn: -1).currentStreak == 2)
        #expect(history([-3, -1, 0], addedOn: -1).currentStreak == 3)
        #expect(history([-3, -1, 0], addedOn: -1).longestStreak == 3)
        #expect(history([-3, 0], addedOn: -1).currentStreak == 1)
    }

    @Test func anUnmarkedDayFromTheStartOnBreaksAStreak() {
        let startIsBlank = history([-6, -4, -1, 0], addedOn: -2)
        #expect(startIsBlank.currentStreak == 2)
        #expect(startIsBlank.longestStreak == 2)
        let dayAfterStartIsBlank = history([-9, -5, -3, -1, 0], addedOn: -3)
        #expect(dayAfterStartIsBlank.currentStreak == 2)
        #expect(dayAfterStartIsBlank.longestStreak == 3)
        #expect(history([-3], addedOn: -1).currentStreak == 0)
        #expect(history([-3], addedOn: -1).longestStreak == 1)
    }

    @Test func aBlankDayIsNotADay() {
        let history = history([-3, -1, 0], addedOn: 0)
        #expect(history.cell(on: today.adding(-2)) == .beforeAdded)
        #expect(history.cell(on: today.adding(-3)) == .done)
        #expect(history.cell(on: today) == .done)
        #expect(self.history([], addedOn: 0).cell(on: today) == .notDone)
        #expect(self.history([], addedOn: -1).cell(on: today.adding(-1)) == .notDone)
    }

    @Test func theLongestStreakMayBeOver() {
        let history = history(Array(-60 ... -42) + Array(-11 ... 0))
        #expect(history.currentStreak == 12)
        #expect(history.longestStreak == 19)
    }

    @Test(arguments: [("2027-01-02", 5), ("2028-03-02", 5), ("2027-03-02", 5), ("2027-05-01", 3)])
    func streaksCrossMonthsAndYears(end: String, length: Int) {
        let end = WorshipDay(id: end)
        let marked = Set((0..<length).map { end.adding(-$0) })
        let history = HabitHistory(marked: marked, addedOn: end.adding(-30), today: end)
        #expect(history.currentStreak == length)
        #expect(history.longestStreak == length)
    }

    @Test func aLeapDayLeftOutBreaksAStreak() {
        let marked: Set = [WorshipDay(id: "2028-02-28"), WorshipDay(id: "2028-03-01")]
        let history = HabitHistory(marked: marked, addedOn: WorshipDay(id: "2028-01-01"), today: WorshipDay(id: "2028-03-01"))
        #expect(history.currentStreak == 1)
        #expect(history.longestStreak == 1)
    }

    @Test func aDayInTheFutureDoesNotCount() {
        let ahead = history([-1, 0, 1, 2, 3])
        #expect(ahead.currentStreak == 2)
        #expect(ahead.longestStreak == 2)
        #expect(ahead.doneCount(inLast: 30) == 2)
        #expect(ahead.cell(on: today.adding(1)) == .notDone)
        let onlyAhead = history([1])
        #expect(onlyAhead.currentStreak == 0)
        #expect(onlyAhead.longestStreak == 0)
        let addedAhead = history([-3, -1, 1], addedOn: 1)
        #expect(addedAhead.currentStreak == 2)
        #expect(addedAhead.longestStreak == 2)
    }

    @Test func theLast30DaysIncludeToday() {
        let history = history([-30, -29, -5, 0])
        #expect(history.doneCount(inLast: 30) == 3)
        #expect(history.doneCount(inLast: 1) == 1)
        #expect(history.doneCount(inLast: 0) == 0)
        #expect(self.history([-29, -5], addedOn: 0).doneCount(inLast: 30) == 2)
    }

    @Test func aNewHabitGetsTheFirstColorNotInUse() {
        func next(after colors: [HabitColor]) -> HabitColor {
            .next(after: colors.map { Habit(id: UUID(), name: "Reading", color: $0) })
        }
        #expect(next(after: []) == .blue)
        #expect(next(after: [.blue, .orange]) == .green)
        #expect(next(after: [.green, .blue, .blue]) == .orange)
        #expect(next(after: HabitColor.allCases) == .blue)
        #expect(next(after: HabitColor.allCases + [.blue]) == .orange)
    }

    @Test func noMarksMeanZero() {
        let history = history([])
        #expect(history.currentStreak == 0)
        #expect(history.longestStreak == 0)
        #expect(history.doneCount(inLast: 30) == 0)
    }
}
