import Foundation
import SwiftData
import Testing
@testable import SakinaKit

@MainActor
final class PlannerHabitTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PlannerHabitTests-\(UUID().uuidString)")
    private let today = WorshipDay(id: "2027-01-15")
    private var yesterday: WorshipDay { today.adding(-1) }
    private var tomorrow: WorshipDay { today.adding(1) }

    private var url: URL { folder.appending(path: "Sakina/Planner.store") }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func habitsAndMarksSurviveReopening() throws {
        let store = PlannerStore(url: url)
        let reading = try add("  قراءة ", .green, to: store)
        let walking = try add("Walking", .pink, to: store)
        store.toggleHabit(reading.id, on: today, today: today)
        store.toggleHabit(reading.id, on: yesterday, today: today)
        store.toggleHabit(walking.id, on: yesterday, today: today)
        #expect(reading.name == "قراءة")
        #expect(reading.color == .green)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.isSaving)
            #expect(store.habits(on: today) == [reading, walking])
            #expect(store.markedHabits(on: today) == [reading.id])
            #expect(store.markedHabits(on: yesterday) == [reading.id, walking.id])
            #expect(store.markedHabits(on: tomorrow).isEmpty)
            #expect(store.history(of: reading.id, today: today)?.currentStreak == 2)
            #expect(store.history(of: walking.id, today: today)?.currentStreak == 1)
        }
    }

    @Test func anEditedHabitKeepsItsMarks() throws {
        let store = PlannerStore(url: url)
        var habit = try add("Reading", .green, to: store)
        store.toggleHabit(habit.id, on: today, today: today)
        habit.name = "Quran"
        habit.color = .indigo
        store.saveHabit(habit)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.habits(on: today) == [habit])
            #expect(store.markedHabits(on: today) == [habit.id])
        }
    }

    @Test(arguments: [true, false])
    func markingTwiceClearsTheMark(isHistoryRead: Bool) throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", to: store)
        if isHistoryRead {
            #expect(store.history(of: habit.id, today: today)?.cell(on: today) == .notDone)
        }
        store.toggleHabit(habit.id, on: today, today: today)
        #expect(store.markedHabits(on: today) == [habit.id])
        if isHistoryRead {
            #expect(store.history(of: habit.id, today: today)?.cell(on: today) == .done)
        }
        store.toggleHabit(habit.id, on: today, today: today)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.markedHabits(on: today).isEmpty)
            #expect(store.history(of: habit.id, today: today)?.cell(on: today) == .notDone)
        }
    }

    @Test func onlyTheLastSevenDaysCanBeMarked() throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", to: store)
        for offset in [-8, -7, -6, 0, 1] {
            store.toggleHabit(habit.id, on: today.adding(offset), today: today)
        }
        for store in [store, PlannerStore(url: url)] {
            let marked = (-9...2).filter { store.markedHabits(on: today.adding($0)) == [habit.id] }
            #expect(marked == [-7, -6, 0])
        }
    }

    @Test func theDayOfTheCellIsMarked() throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", to: store)
        store.toggleHabit(habit.id, on: today, today: tomorrow)
        store.toggleHabit(habit.id, on: today.adding(-6), today: tomorrow)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.markedHabits(on: today) == [habit.id])
            #expect(store.markedHabits(on: today.adding(-6)) == [habit.id])
            #expect(store.markedHabits(on: tomorrow).isEmpty)
        }
    }

    @Test func quickMarksAreAllKept() throws {
        let store = PlannerStore(url: url)
        let habits = try ["A", "B", "C"].map { try add($0, to: store) }
        for habit in habits {
            store.toggleHabit(habit.id, on: today, today: today)
        }
        #expect(PlannerStore(url: url).markedHabits(on: today) == Set(habits.map(\.id)))
        let records = try context().fetch(FetchDescriptor<PlannerSchema.HabitDayRecord>())
        #expect(records.map(\.day) == [today.id])
        #expect(records.map(\.habits) == [habits.map(\.id.uuidString)])
    }

    @Test func removingKeepsPastDays() throws {
        let store = PlannerStore(url: url)
        let removed = try add("Reading", on: yesterday, to: store)
        let kept = try add("Walking", on: yesterday, to: store)
        store.toggleHabit(removed.id, on: yesterday, today: today)
        store.removeHabit(removed.id, from: today)
        store.toggleHabit(removed.id, on: today, today: today)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.habits(on: yesterday) == [removed, kept])
            #expect(store.habits(on: today) == [kept])
            #expect(store.habits(on: tomorrow) == [kept])
            #expect(store.markedHabits(on: yesterday) == [removed.id])
            #expect(store.markedHabits(on: today).isEmpty)
            #expect(store.history(of: removed.id, today: yesterday)?.currentStreak == 1)
        }
    }

    @Test func aNewHabitWithTheSameNameStartsAgain() throws {
        let store = PlannerStore(url: url)
        let old = try add("Reading", on: yesterday, to: store)
        store.toggleHabit(old.id, on: yesterday, today: today)
        store.removeHabit(old.id, from: today)
        let new = try add("Reading", to: store)
        #expect(new.id != old.id)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.habits(on: today) == [new])
            #expect(store.markedHabits(on: yesterday) == [old.id])
            #expect(store.history(of: new.id, today: today)?.currentStreak == 0)
            #expect(store.history(of: new.id, today: today)?.longestStreak == 0)
            #expect(store.history(of: old.id, today: today)?.currentStreak == 1)
        }
    }

    @Test func whatIsAddedStaysWhenTheDayMovesBack() throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", on: tomorrow, to: store)
        #expect(store.habits(on: today) == [habit])
        store.toggleHabit(habit.id, on: today, today: today)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.habits(on: today) == [habit])
            #expect(store.markedHabits(on: today) == [habit.id])
            #expect(store.history(of: habit.id, today: today)?.cell(on: today) == .done)
            #expect(store.history(of: habit.id, today: today)?.currentStreak == 1)
        }
    }

    @Test func habitsKeepTheirOrder() throws {
        let store = PlannerStore(url: url)
        let habits = try ["A", "B", "C", "D"].map { try add($0, on: yesterday, to: store) }
        store.removeHabit(habits[1].id, from: today)
        store.moveHabit(habits[0].id, by: 1, on: today)
        #expect(names(in: store, on: today) == "CAD")
        store.moveHabit(habits[3].id, by: -2, on: today)
        #expect(names(in: store, on: today) == "DCA")
        store.moveHabit(habits[3].id, by: -1, on: today)
        store.moveHabit(habits[0].id, by: 1, on: today)
        store.moveHabit(habits[1].id, by: 1, on: today)
        _ = try add("E", to: store)
        for store in [store, PlannerStore(url: url)] {
            #expect(names(in: store, on: today) == "DCAE")
            #expect(names(in: store, on: yesterday) == "DBCAE")
        }
    }

    @Test func aBlankNameIsNotSaved() throws {
        let store = PlannerStore(url: url)
        store.addHabit(name: " \n", color: .blue, on: today)
        #expect(store.habits(on: today).isEmpty)
        let habit = try add("Reading", to: store)
        var blank = habit
        blank.name = "  "
        blank.color = .pink
        store.saveHabit(blank)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.habits(on: today) == [habit])
        }
    }

    @Test func anUnknownHabitChangesNothing() throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", to: store)
        let unknown = Habit(id: UUID(), name: "Lost", color: .pink)
        store.saveHabit(unknown)
        store.moveHabit(unknown.id, by: 1, on: today)
        store.removeHabit(unknown.id, from: today)
        store.toggleHabit(unknown.id, on: today, today: today)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.habits(on: today) == [habit])
            #expect(store.markedHabits(on: today).isEmpty)
            #expect(store.history(of: unknown.id, today: today) == nil)
            #expect(store.isSaving)
        }
    }

    @Test func anUnknownColorIsShownAsBlue() throws {
        _ = try add("Reading", .green, to: PlannerStore(url: url))
        try runSQL("UPDATE ZHABITRECORD SET ZCOLOR = 'silver'", on: url)
        let store = PlannerStore(url: url)
        var habit = try #require(store.habits(on: today).first)
        #expect(habit.color == .blue)
        habit.name = "Quran"
        store.saveHabit(habit)
        let renamed = try #require(try context().fetch(FetchDescriptor<PlannerSchema.HabitRecord>()).first)
        #expect(renamed.name == "Quran")
        #expect(renamed.color == "silver")
        habit.color = .teal
        store.saveHabit(habit)
        #expect(PlannerStore(url: url).habits(on: today) == [habit])
    }

    @Test func aFailedSaveKeepsTheMarkUntilTheNextOne() throws {
        let habit = try add("Reading", to: PlannerStore(url: url))
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        store.toggleHabit(habit.id, on: today, today: today)
        let added = try add("Walking", to: store)
        #expect(!store.isSaving)
        #expect(store.markedHabits(on: today) == [habit.id])
        #expect(store.history(of: habit.id, today: today)?.currentStreak == 1)

        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        #expect(PlannerStore(url: url).markedHabits(on: today).isEmpty)
        let task = PlannedTask(
            id: UUID(), name: "Report", day: CivilDay(id: today.id), startMinute: 600, minutes: 60, isDone: false
        )
        store.save(task)
        #expect(store.isSaving)
        let reopened = PlannerStore(url: url)
        #expect(reopened.markedHabits(on: today) == [habit.id])
        #expect(reopened.habits(on: today) == [habit, added])
        #expect(reopened.tasks(on: task.day) == [task])
    }

    @Test func aMarkWaitingToBeSavedIsRetriedWithTheFocusTimer() throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", to: store)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        store.toggleHabit(habit.id, on: today, today: today)
        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        store.saveWaitingChanges()
        #expect(store.isSaving)
        #expect(PlannerStore(url: url).markedHabits(on: today) == [habit.id])
    }

    @Test func aDayThatCannotBeReadIsNotOverwritten() throws {
        let first = PlannerStore(url: url)
        let marked = try add("Reading", to: first)
        let other = try add("Walking", to: first)
        first.toggleHabit(marked.id, on: today, today: today)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZHABITDAYRECORD RENAME TO ZHIDDEN", on: url)
        #expect(isNotified { store.isSaving } when: { store.toggleHabit(other.id, on: today, today: today) })
        #expect(!store.isSaving)
        #expect(store.markedHabits(on: today).isEmpty)

        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZHABITDAYRECORD", on: url)
        #expect(store.isSaving)
        #expect(store.markedHabits(on: today) == [marked.id])
        #expect(PlannerStore(url: url).markedHabits(on: today) == [marked.id])
    }

    @Test func aHistoryThatCannotBeReadIsReported() throws {
        let first = PlannerStore(url: url)
        let habit = try add("Reading", to: first)
        first.toggleHabit(habit.id, on: today, today: today)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZHABITDAYRECORD RENAME TO ZHIDDEN", on: url)
        #expect(store.history(of: habit.id, today: today) == nil)
        #expect(!store.isSaving)
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZHABITDAYRECORD", on: url)
        #expect(store.isSaving)
        #expect(store.history(of: habit.id, today: today)?.currentStreak == 1)
    }

    @Test(arguments: ["ZHABITRECORD", "ZHABITDAYRECORD"])
    func aFileWhoseHabitsCannotBeReadIsNotChanged(table: String) throws {
        let first = PlannerStore(url: url)
        let habit = try add("Reading", to: first)
        first.toggleHabit(habit.id, on: today, today: today)
        try runSQL("ALTER TABLE \(table) RENAME TO ZHIDDEN", on: url)
        let store = PlannerStore(url: url)
        #expect(!store.isSaving)
        let lost = try add("Walking", to: store)
        store.toggleHabit(lost.id, on: today, today: today)
        #expect(store.markedHabits(on: today) == [lost.id])
        #expect(!store.isSaving)
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO \(table)", on: url)
        let reopened = PlannerStore(url: url)
        #expect(reopened.habits(on: today) == [habit])
        #expect(reopened.markedHabits(on: today) == [habit.id])
    }

    @Test func aHistoryFollowsTheDayAndTheMarks() throws {
        let store = PlannerStore(url: url)
        let habit = try add("Reading", on: today.adding(-5), to: store)
        let other = try add("Walking", on: today.adding(-5), to: store)
        store.toggleHabit(habit.id, on: yesterday, today: today)
        #expect(store.history(of: habit.id, today: today)?.currentStreak == 1)
        #expect(store.history(of: other.id, today: today)?.currentStreak == 0)
        #expect(store.history(of: habit.id, today: tomorrow)?.currentStreak == 0)
        #expect(store.history(of: habit.id, today: today)?.currentStreak == 1)
        store.toggleHabit(habit.id, on: today.adding(-2), today: today)
        store.toggleHabit(other.id, on: today, today: today)
        #expect(store.history(of: habit.id, today: today)?.currentStreak == 2)
        #expect(store.history(of: other.id, today: today)?.currentStreak == 1)
        #expect(store.markedHabits(on: today.adding(-3)).isEmpty)
    }

    @Test func aHistoryThatCanBeReadCoversItsDays() throws {
        let habit = try add("Reading", to: PlannerStore(url: url))
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZHABITDAYRECORD RENAME TO ZHIDDEN", on: url)
        #expect(store.markedHabits(on: today).isEmpty)
        #expect(!store.hasReadHabits(on: today))
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZHABITDAYRECORD", on: url)
        #expect(store.history(of: habit.id, today: today) != nil)
        #expect(store.hasReadHabits(on: today))
    }

    @Test func habitChangesReachWhoeverReadThem() throws {
        let store = PlannerStore(url: url)
        #expect(isNotified { store.habits(on: today) } when: {
            store.addHabit(name: "Reading", color: .blue, on: today)
        })
        let habit = try #require(store.habits(on: today).first)
        #expect(isNotified { store.markedHabits(on: today) } when: {
            store.toggleHabit(habit.id, on: today, today: today)
        })
        #expect(isNotified { store.history(of: habit.id, today: today) } when: {
            store.toggleHabit(habit.id, on: today, today: today)
        })
        #expect(isNotified { store.habits(on: today) } when: { store.removeHabit(habit.id, from: today) })
    }

    private func add(
        _ name: String, _ color: HabitColor = .blue, on day: WorshipDay? = nil, to store: PlannerStore
    ) throws -> Habit {
        store.addHabit(name: name, color: color, on: day ?? today)
        return try #require(store.habits(on: day ?? today).last)
    }

    private func names(in store: PlannerStore, on day: WorshipDay) -> String {
        store.habits(on: day).map(\.name).joined()
    }

    private func context() throws -> ModelContext {
        let file = StoreFile(PlannerSchema.self, migrations: PlannerMigrations.self, url: url) { _ in }
        try #require(file.isSaving)
        return ModelContext(file.container)
    }
}
