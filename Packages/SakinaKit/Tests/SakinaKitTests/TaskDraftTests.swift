import Foundation
import Testing
@testable import SakinaKit

struct TaskDraftTests {
    private let today = CivilDay(id: "2027-01-15")

    @Test(arguments: [(11 * 60 + 20, 11 * 60 + 30), (11 * 60 + 30, 11 * 60 + 30), (11 * 60 + 31, 12 * 60), (0, 0)])
    func aNewDraftStartsAtTheNextHalfHour(now: Int, start: Int) throws {
        let draft = try draft(on: today, atMinute: now)
        #expect(draft.day == today)
        #expect(draft.startMinute == start)
        #expect(draft.minutes == 60)
        #expect(draft.name.isEmpty)
    }

    @Test func aDraftLateAtNightMovesToTomorrow() throws {
        let draft = try draft(on: today, atMinute: 23 * 60 + 40)
        #expect(draft.day == today.adding(1))
        #expect(draft.startMinute == 0)
    }

    @Test func aDraftLateAtNightKeepsAnotherChosenDay() throws {
        let draft = try draft(on: today.adding(5), atMinute: 23 * 60 + 40)
        #expect(draft.day == today.adding(5))
        #expect(draft.startMinute == 0)
    }

    @Test func anEarlierEndMeansTheNextDay() throws {
        let cairo = try calendar(in: "Africa/Cairo")
        var draft = TaskDraft(task(at: 23 * 60))
        #expect(draft.endMinute(in: cairo) == 0)
        draft.setEndMinute(60, in: cairo)
        #expect(draft.minutes == 120)
        #expect(draft.endMinute(in: cairo) == 60)
        draft.setEndMinute(23 * 60 + 45, in: cairo)
        #expect(draft.minutes == 45)
        #expect(draft.isValid)
    }

    @Test(arguments: ["2027-01-15", "2027-03-14", "2027-11-07"], [90, 150, 660])
    func theSameEndIsNotValid(day: String, start: Int) throws {
        let newYork = try calendar(in: "America/New_York")
        var draft = TaskDraft(task(on: CivilDay(id: day), at: start, for: 25))
        draft.setEndMinute(start, in: newYork)
        #expect(draft.minutes == 0)
        #expect(!draft.isValid)
        #expect(draft.task(replacing: nil) == nil)
    }

    @Test(arguments: [
        EndCase("ordinary", "America/New_York", "2027-01-15", from: 90, to: 210, lasts: 120),
        EndCase("ordinary, over midnight", "America/New_York", "2027-01-15", from: 1410, to: 30, lasts: 60),
        EndCase("spring", "America/New_York", "2027-03-14", from: 90, to: 210, lasts: 60),
        EndCase("spring, before the change", "America/New_York", "2027-03-14", from: 60, to: 90, lasts: 30),
        EndCase("spring, over midnight", "America/New_York", "2027-03-13", from: 1410, to: 210, lasts: 180),
        EndCase("spring, missing hour", "America/New_York", "2027-03-14", from: 90, to: 150, shows: 210, lasts: 60),
        EndCase("autumn, first of the repeated hour", "America/New_York", "2027-11-07", from: 30, to: 90, lasts: 60),
        EndCase("autumn, after the repeated hour", "America/New_York", "2027-11-07", from: 30, to: 150, lasts: 180),
        EndCase("autumn, back inside the repeated hour", "America/New_York", "2027-11-07", from: 90, to: 75, lasts: 45),
        EndCase("autumn, over midnight", "America/New_York", "2027-11-06", from: 1410, to: 150, lasts: 240),
        EndCase("autumn, longer than a day can be", "America/New_York", "2027-11-07", from: 30, to: 15, shows: 1409, lasts: 1439),
        EndCase("spring at midnight", "Africa/Cairo", "2027-04-29", from: 1410, to: 30, shows: 90, lasts: 60),
        EndCase("autumn at midnight", "Africa/Cairo", "2027-10-28", from: 1350, to: 0, lasts: 150),
    ])
    func theEndIsAClockTimeOnTheDraftsDay(end: EndCase) throws {
        let calendar = try calendar(in: end.zone)
        var draft = TaskDraft(task(on: CivilDay(id: end.day), at: end.start, for: 25))
        draft.setEndMinute(end.typed, in: calendar)
        #expect(draft.minutes == end.minutes)
        #expect(draft.endMinute(in: calendar) == end.shown)
        #expect(try clock(#require(draft.task(replacing: nil)), in: calendar) == end.shown)
    }

    @Test(arguments: [
        ("2027-01-15", 90, 60, 150), ("2027-03-14", 90, 60, 210), ("2027-03-14", 90, 30, 180),
        ("2027-11-07", 90, 60, 90), ("2027-11-07", 30, 120, 90), ("2027-03-13", 1410, 1439, 29),
    ])
    func aLengthIsElapsedTimeAndTypingTheShownEndKeepsIt(day: String, start: Int, minutes: Int, end: Int) throws {
        let newYork = try calendar(in: "America/New_York")
        var draft = TaskDraft(task(on: CivilDay(id: day), at: start, for: minutes))
        #expect(draft.endMinute(in: newYork) == end)
        #expect(try clock(#require(draft.task(replacing: nil)), in: newYork) == end)
        draft.setEndMinute(end, in: newYork)
        #expect(draft.minutes == minutes)
    }

    @Test func movingTheStartOrTheDayKeepsTheLength() throws {
        let newYork = try calendar(in: "America/New_York")
        var draft = TaskDraft(task(on: CivilDay(id: "2027-03-13"), at: 90, for: 120))
        #expect(draft.endMinute(in: newYork) == 210)
        draft.day = CivilDay(id: "2027-03-14")
        #expect(draft.minutes == 120)
        #expect(draft.endMinute(in: newYork) == 270)
        draft.startMinute = 240
        #expect(draft.minutes == 120)
        #expect(draft.endMinute(in: newYork) == 360)
    }

    @Test(arguments: [(-1, 60), (1440, 60), (600, 0), (600, -5), (600, 1440)])
    func timesOutsideADayAreNotValid(start: Int, minutes: Int) {
        var draft = TaskDraft(task(at: 11 * 60))
        draft.startMinute = start
        draft.minutes = minutes
        #expect(!draft.isValid)
    }

    @Test func aBlankNameIsNotValid() {
        var draft = TaskDraft(task(at: 11 * 60))
        draft.name = "  \n"
        #expect(!draft.isValid)
        #expect(draft.task(replacing: nil) == nil)
    }

    @Test func anEditKeepsTheTaskAndItsMark() throws {
        var old = task(at: 11 * 60)
        old.isDone = true
        var draft = TaskDraft(old)
        #expect(draft.task(replacing: old) == old)
        draft.name = " Call home "
        draft.day = today.adding(1)
        #expect(draft.task(replacing: old) == PlannedTask(
            id: old.id, name: "Call home", day: today.adding(1), startMinute: 11 * 60, minutes: 60, isDone: true
        ))
        let new = try #require(draft.task(replacing: nil))
        #expect(new.id != old.id)
        #expect(!new.isDone)
    }

    private func draft(on day: CivilDay, atMinute minute: Int) throws -> TaskDraft {
        let calendar = try calendar(in: "Africa/Cairo")
        let now = today.start(in: calendar).addingTimeInterval(TimeInterval(minute * 60 + 20))
        return TaskDraft(on: day, at: now, in: calendar)
    }

    private func task(at startMinute: Int) -> PlannedTask {
        task(on: today, at: startMinute, for: 60)
    }

    private func task(on day: CivilDay, at startMinute: Int, for minutes: Int) -> PlannedTask {
        PlannedTask(
            id: UUID(), name: "Report", day: day, startMinute: startMinute, minutes: minutes, isDone: false
        )
    }

    private func clock(_ task: PlannedTask, in calendar: Calendar) -> Int {
        let time = calendar.dateComponents([.hour, .minute], from: task.interval(in: calendar).end)
        return time.hour! * 60 + time.minute!
    }
}

struct EndCase: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let zone: String, day: String
    let start: Int, typed: Int, shown: Int, minutes: Int

    init(_ name: String, _ zone: String, _ day: String, from start: Int, to typed: Int, shows shown: Int? = nil, lasts minutes: Int) {
        testDescription = name
        self.zone = zone
        self.day = day
        self.start = start
        self.typed = typed
        self.shown = shown ?? typed
        self.minutes = minutes
    }
}
