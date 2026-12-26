import Foundation
import Testing
@testable import SakinaKit

struct DayOverviewTests {
    private let yesterday = CivilDay(id: "2027-01-14")
    private let today = CivilDay(id: "2027-01-15")
    private let tomorrow = CivilDay(id: "2027-01-16")

    @Test func aRunningTaskComesBeforeTheNext() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let running = task("Report", on: today, at: 600)
        let next = task("Call", on: today, at: 660)
        let later = task("Walk", on: today, at: 720)
        let tasks = [later, next, running]
        let start = today.date(atMinute: 600, in: calendar)
        #expect(TaskCard(tasks, at: start, in: calendar) == .running(running, remaining: 3600, progress: 0))
        #expect(TaskCard(tasks, at: start.addingTimeInterval(900), in: calendar)
            == .running(running, remaining: 2700, progress: 0.25))
        #expect(TaskCard(tasks, at: start.addingTimeInterval(-1), in: calendar) == .next(running, start: start))
        #expect(TaskCard(tasks, at: start.addingTimeInterval(3600), in: calendar)
            == .running(next, remaining: 3600, progress: 0))
    }

    @Test func ofTwoRunningTasksTheOneEndingFirstShows() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let long = task("Report", on: today, at: 600, for: 120)
        let short = task("Call", on: today, at: 630, for: 60)
        let now = today.date(atMinute: 660, in: calendar)
        #expect(TaskCard([long, short], at: now, in: calendar) == .running(short, remaining: 1800, progress: 0.5))
    }

    @Test func aDoneTaskGivesWayToTheNext() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let done = task("Report", on: today, at: 600, isDone: true)
        let doneLater = task("Call", on: today, at: 660, isDone: true)
        let next = task("Walk", on: today, at: 720)
        let now = today.date(atMinute: 630, in: calendar)
        #expect(TaskCard([done, doneLater, next], at: now, in: calendar)
            == .next(next, start: today.date(atMinute: 720, in: calendar)))
    }

    @Test func afterTheLastTaskNothingIsLeft() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let tasks = [task("Report", on: today, at: 600), task("Call", on: tomorrow, at: 0)]
        #expect(TaskCard(tasks, at: today.date(atMinute: 660, in: calendar), in: calendar) == .nothingLeft)
        #expect(TaskCard([], at: today.date(atMinute: 660, in: calendar), in: calendar) == .nothingLeft)
    }

    @MainActor
    @Test func atHalfPastMidnightTheTaskIsTheRunningOne() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "DayOverviewTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let calendar = try calendar(in: "Africa/Cairo")
        let store = PlannerStore(url: folder.appending(path: "Planner.store"))
        let late = task("Late", on: yesterday, at: 23 * 60 + 30, for: 90)
        store.save(late)
        store.save(task("Report", on: today, at: 600))
        let now = today.date(atMinute: 30, in: calendar)
        let tasks = store.shownTasks(on: CivilDay(of: now, in: calendar), at: now, in: calendar)
        #expect(TaskCard(tasks, at: now, in: calendar) == .running(late, remaining: 1800, progress: 2.0 / 3))

        let cairo = PrayerLocation(
            latitude: 30.0444, longitude: 31.2357, timeZoneID: "Africa/Cairo", countryCode: "EG", displayName: "Cairo"
        )
        let clock = WorshipClock(
            scheduler: PrayerScheduler(location: cairo, settings: PrayerSettings()), timeZone: calendar.timeZone
        )
        #expect(clock.day(at: now).id == yesterday.id)
    }

    private func task(
        _ name: String, on day: CivilDay, at startMinute: Int, for minutes: Int = 60, isDone: Bool = false
    ) -> PlannedTask {
        PlannedTask(id: UUID(), name: name, day: day, startMinute: startMinute, minutes: minutes, isDone: isDone)
    }
}
