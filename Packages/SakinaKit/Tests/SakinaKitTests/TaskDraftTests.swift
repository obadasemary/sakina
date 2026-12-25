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

    @Test func anEarlierEndMeansTheNextDay() {
        var draft = TaskDraft(task(at: 23 * 60))
        #expect(draft.endMinute == 0)
        draft.endMinute = 60
        #expect(draft.minutes == 120)
        #expect(draft.endMinute == 60)
        draft.endMinute = 23 * 60 + 45
        #expect(draft.minutes == 45)
        #expect(draft.isValid)
    }

    @Test func theSameEndIsNotValid() {
        var draft = TaskDraft(task(at: 11 * 60))
        draft.endMinute = 11 * 60
        #expect(!draft.isValid)
        #expect(draft.task(replacing: nil) == nil)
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
        PlannedTask(
            id: UUID(), name: "Report", day: today, startMinute: startMinute, minutes: 60, isDone: false
        )
    }
}
