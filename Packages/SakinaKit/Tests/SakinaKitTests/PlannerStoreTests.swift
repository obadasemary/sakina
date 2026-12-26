import CoreData
import Foundation
import Testing
@testable import SakinaKit

@MainActor
final class PlannerStoreTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "PlannerStoreTests-\(UUID().uuidString)")
    private let yesterday = CivilDay(id: "2027-01-14")
    private let today = CivilDay(id: "2027-01-15")
    private let tomorrow = CivilDay(id: "2027-01-16")

    private var url: URL { folder.appending(path: "Sakina/Planner.store") }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func tasksSurviveReopening() {
        let report = PlannedTask(
            id: UUID(), name: "تقرير Q1", day: today, startMinute: 23 * 60 + 30, minutes: 90, isDone: true
        )
        let call = task("Call", on: tomorrow, at: 0)
        let store = PlannerStore(url: url)
        store.save(report)
        store.save(call)
        #expect(store.isSaving)

        let reopened = PlannerStore(url: url)
        #expect(reopened.isSaving)
        #expect(reopened.tasks(on: today) == [report])
        #expect(reopened.tasks(on: tomorrow) == [call])
        #expect(reopened.tasks(on: yesterday).isEmpty)
    }

    @Test func aNewStoreOpensAtVersion3() throws {
        let store = PlannerStore(url: url)
        #expect(store.isSaving)
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        #expect(metadata[NSStoreModelVersionIdentifiersKey] as? [String] == ["3.0.0"])
    }

    @Test func focusIsKeptByDay() throws {
        let store = PlannerStore(url: url)
        let day = WorshipDay(id: today.id)
        let first = stretch(seconds: 60)
        #expect(isNotified { store.focusSeconds(on: day) } when: { store.save(first, nil, on: day) })
        store.save(stretch(id: first.id, seconds: 120), nil, on: day)
        store.save(stretch(seconds: 300), nil, on: day)
        store.save(stretch(seconds: 600), nil, on: day.adding(-1))
        for store in [store, PlannerStore(url: url)] {
            #expect(store.focusSeconds(on: day) == 420)
            #expect(store.focusSeconds(on: day.adding(-1)) == 600)
            #expect(store.focusSeconds(on: day.adding(1)) == 0)
        }
    }

    @Test func aDayFirstReadAfterAFailedSaveShowsItsFocus() throws {
        let day = WorshipDay(id: today.id)
        let first = stretch(seconds: 60)
        PlannerStore(url: url).save(first, nil, on: day)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        store.save(stretch(id: first.id, seconds: 120), nil, on: day)
        #expect(!store.isSaving)
        #expect(store.focusSeconds(on: day) == 120)
    }

    @Test func focusThatCannotBeReadIsReported() throws {
        let store = PlannerStore(url: url)
        let day = WorshipDay(id: today.id)
        PlannerStore(url: url).save(stretch(seconds: 60), nil, on: day)
        try runSQL("ALTER TABLE ZFOCUSRECORD RENAME TO ZHIDDEN", on: url)
        #expect(store.focusSeconds(on: day) == 0)
        #expect(!store.isSaving)
        #expect(!PlannerStore(url: url).isSaving)
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZFOCUSRECORD", on: url)
        #expect(store.isSaving)
        #expect(store.focusSeconds(on: day) == 60)
    }

    @Test func aSessionThatCannotBeReadIsReported() throws {
        let now = NotchMoment(date: .now, awakeTime: 0)
        let saved = SavedFocusSession(
            session: FocusSession(.stopwatch, at: now), day: today.id, savedAt: now.date, awakeTime: 0
        )
        PlannerStore(url: url).save(nil, saved, on: WorshipDay(id: today.id))
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZFOCUSSTATERECORD RENAME TO ZHIDDEN", on: url)
        #expect(isNotified { store.isSaving } when: { _ = store.savedSession })
        #expect(store.savedSession == nil)
        #expect(!store.isSaving)
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZFOCUSSTATERECORD", on: url)
        #expect(store.isSaving)
        #expect(store.savedSession == saved)
    }

    @Test func tasksComeByStartThenName() {
        let tasks = [
            task("C", on: today, at: 600), task("B", on: today, at: 600),
            task("D", on: today, at: 540), task("A", on: today, at: 660),
        ]
        let store = PlannerStore(url: url)
        tasks.forEach(store.save)
        #expect(store.tasks(on: today).map(\.name) == ["D", "B", "C", "A"])
        #expect(PlannerStore(url: url).tasks(on: today).map(\.name) == ["D", "B", "C", "A"])
    }

    @Test func aTaskFromLastNightStaysWhileItRuns() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let store = PlannerStore(url: url)
        let late = PlannedTask(
            id: UUID(), name: "Late", day: yesterday, startMinute: 23 * 60 + 30, minutes: 90, isDone: false
        )
        let early = task("Early", on: today, at: 0)
        store.save(late)
        store.save(task("Over", on: yesterday, at: 600))
        store.save(early)
        let midnight = today.start(in: calendar)
        let halfPast = midnight.addingTimeInterval(1800)

        #expect(store.shownTasks(on: today, at: halfPast, in: calendar) == [late, early])
        #expect(late.interval(in: calendar).end.timeIntervalSince(halfPast) == 1800)
        #expect(store.shownTasks(on: today, at: midnight.addingTimeInterval(3600), in: calendar) == [early])
        #expect(store.shownTasks(on: tomorrow, at: halfPast, in: calendar).isEmpty)
        #expect(store.shownTasks(on: yesterday, at: halfPast, in: calendar).map(\.name) == ["Over", "Late"])
        #expect(store.shownTasks(on: today, at: midnight.addingTimeInterval(-60), in: calendar) == [early])

        store.setDone(true, late.id)
        #expect(store.shownTasks(on: today, at: halfPast, in: calendar) == [early])
    }

    @Test func aTaskThatCrossesTwoMidnightsStaysWhileItRuns() throws {
        let newYork = try calendar(in: "America/New_York")
        let store = PlannerStore(url: url)
        let saturday = CivilDay(id: "2027-03-13"), monday = CivilDay(id: "2027-03-15")
        let long = PlannedTask(
            id: UUID(), name: "Long", day: saturday, startMinute: 23 * 60 + 30, minutes: 1439, isDone: false
        )
        let early = task("Early", on: monday, at: 0)
        store.save(long)
        store.save(task("Over", on: saturday, at: 600))
        store.save(early)
        let midnight = monday.start(in: newYork)

        #expect(long.interval(in: newYork).end == midnight.addingTimeInterval(29 * 60))
        #expect(store.shownTasks(on: monday, at: midnight.addingTimeInterval(600), in: newYork) == [long, early])
        #expect(store.shownTasks(on: monday, at: midnight.addingTimeInterval(29 * 60), in: newYork) == [early])
        #expect(store.shownTasks(on: monday.adding(-1), at: midnight.addingTimeInterval(-60), in: newYork) == [long])
    }

    @Test(arguments: [true, false])
    func editingMovesATaskToItsNewDay(bothDaysAreRead: Bool) {
        var report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)

        let store = PlannerStore(url: url)
        if bothDaysAreRead {
            #expect(store.tasks(on: today) == [report])
            #expect(store.tasks(on: tomorrow).isEmpty)
        }
        report.day = tomorrow
        store.save(report)
        #expect(store.tasks(on: today).isEmpty)
        #expect(store.tasks(on: tomorrow) == [report])

        let reopened = PlannerStore(url: url)
        #expect(reopened.tasks(on: today).isEmpty)
        #expect(reopened.tasks(on: tomorrow) == [report])
    }

    @Test func deletingSurvivesReopening() {
        let report = task("Report", on: today, at: 600)
        let call = task("Call", on: today, at: 660)
        do {
            let store = PlannerStore(url: url)
            store.save(report)
            store.save(call)
        }
        let store = PlannerStore(url: url)
        store.delete(report.id)
        #expect(store.tasks(on: today) == [call])
        #expect(PlannerStore(url: url).tasks(on: today) == [call])
    }

    @Test func aMarkSurvivesReopening() {
        var report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        PlannerStore(url: url).setDone(true, report.id)
        report.isDone = true
        #expect(PlannerStore(url: url).tasks(on: today) == [report])
        PlannerStore(url: url).setDone(false, report.id)
        report.isDone = false
        #expect(PlannerStore(url: url).tasks(on: today) == [report])
    }

    @Test func aTaskIsFoundAsItIsNow() {
        var report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        let store = PlannerStore(url: url)
        #expect(store.task(report.id) == report)
        store.setDone(true, report.id)
        report.isDone = true
        #expect(store.task(report.id) == report)
        store.delete(report.id)
        #expect(store.task(report.id) == nil)
        #expect(store.task(UUID()) == nil)
        #expect(store.isSaving)
    }

    @Test func anUnknownTaskChangesNothing() {
        let store = PlannerStore(url: url)
        let report = task("Report", on: today, at: 600)
        store.save(report)
        store.delete(report.id)
        store.setDone(true, report.id)
        store.delete(UUID())
        #expect(store.tasks(on: today).isEmpty)
        #expect(store.isSaving)
        #expect(PlannerStore(url: url).tasks(on: today).isEmpty)
    }

    @Test func aTaskThatIsNotValidIsNotSaved() {
        let store = PlannerStore(url: url)
        var report = task(" ", on: today, at: 600)
        store.save(report)
        report.name = "Report"
        report.minutes = 1440
        store.save(report)
        #expect(store.tasks(on: today).isEmpty)
        #expect(PlannerStore(url: url).tasks(on: today).isEmpty)
    }

    @Test(arguments: PlannerChange.allCases)
    func aFailedSaveKeepsTheChangeUntilTheNextOne(change: PlannerChange) throws {
        let report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        let store = PlannerStore(url: url)
        #expect(store.tasks(on: today) == [report])

        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        let expected = apply(change, to: report, in: store)
        #expect(!store.isSaving)
        #expect(store.tasks(on: today) == expected.filter { $0.day == today })
        #expect(store.tasks(on: tomorrow) == expected.filter { $0.day == tomorrow })

        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        let other = task("Other", on: yesterday, at: 600)
        store.save(other)
        #expect(store.isSaving)
        for store in [store, PlannerStore(url: url)] {
            #expect(store.tasks(on: today) == expected.filter { $0.day == today })
            #expect(store.tasks(on: tomorrow) == expected.filter { $0.day == tomorrow })
            #expect(store.tasks(on: yesterday) == [other])
        }
    }

    @Test(arguments: [PlannerChange.move, .delete])
    func aDayFirstReadAfterAFailedSaveShowsTheChange(change: PlannerChange) throws {
        let report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        let expected = apply(change, to: report, in: store)
        #expect(!store.isSaving)
        #expect(store.tasks(on: today).isEmpty)
        #expect(store.tasks(on: tomorrow) == expected)
    }

    @Test func aTaskAddedAndDeletedWhileSavingFailsLeavesNothing() throws {
        let store = PlannerStore(url: url)
        let report = task("Report", on: today, at: 600)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        store.save(report)
        store.delete(report.id)
        #expect(store.tasks(on: today).isEmpty)
        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        store.save(task("Other", on: yesterday, at: 600))
        #expect(store.isSaving)
        #expect(PlannerStore(url: url).tasks(on: today).isEmpty)
    }

    @Test func aDayThatCannotBeReadIsNotOverwritten() throws {
        let report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZTASKRECORD RENAME TO ZHIDDEN", on: url)
        #expect(isNotified { store.isSaving } when: { store.save(task("Lost", on: today, at: 660)) })
        store.setDone(true, report.id)
        store.delete(report.id)
        #expect(!store.isSaving)
        #expect(store.tasks(on: today).isEmpty)

        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZTASKRECORD", on: url)
        #expect(store.isSaving)
        #expect(store.tasks(on: today) == [report])
        #expect(PlannerStore(url: url).tasks(on: today) == [report])
    }

    @Test(arguments: [PlannerChange.done, .delete])
    func aChangeToATaskThatCannotBeFoundIsReported(change: PlannerChange) throws {
        let report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZTASKRECORD RENAME TO ZHIDDEN", on: url)
        #expect(isNotified { store.isSaving } when: { _ = apply(change, to: report, in: store) })
        #expect(!store.isSaving)
        #expect(!store.isSaving)

        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZTASKRECORD", on: url)
        #expect(store.isSaving)
        #expect(store.tasks(on: today) == [report])
    }

    @Test func aTaskStaysWhereItWasWhenItsNewDayCannotBeRead() throws {
        let report = task("Report", on: today, at: 600)
        let store = PlannerStore(url: url)
        store.save(report)
        try runSQL("ALTER TABLE ZTASKRECORD RENAME TO ZHIDDEN", on: url)
        var moved = report
        moved.day = tomorrow
        store.save(moved)
        #expect(!store.isSaving)
        #expect(store.tasks(on: today) == [report])
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZTASKRECORD", on: url)
        #expect(PlannerStore(url: url).tasks(on: today) == [report])
    }

    @Test func readingADayThatCannotBeReadIsReported() throws {
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZTASKRECORD RENAME TO ZHIDDEN", on: url)
        #expect(!isNotified { store.isSaving } when: { _ = store.tasks(on: today) })
        #expect(!store.isSaving)
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZTASKRECORD", on: url)
        #expect(store.isSaving)
    }

    @Test(arguments: ["ZTASKRECORD", "ZFOCUSRECORD", "ZHABITDAYRECORD"])
    func aSavedTaskIsKnownWhileAnotherDayCannotBeRead(table: String) throws {
        let store = PlannerStore(url: url)
        let report = task("Report", on: today, at: 600)
        store.save(report)
        try runSQL("ALTER TABLE \(table) RENAME TO ZHIDDEN", on: url)
        let day = WorshipDay(id: yesterday.id)
        #expect(store.tasks(on: yesterday).isEmpty && store.focusSeconds(on: day) == 0)
        #expect(store.markedHabits(on: day).isEmpty)
        #expect(!store.isSaving)
        #expect(store.canWrite)
        #expect(store.isSaved(report, as: report.id))
        guard table != "ZTASKRECORD" else { return }
        store.setDone(true, report.id)
        var done = report
        done.isDone = true
        #expect(store.isSaved(done, as: report.id))
        #expect(!store.isSaved(report, as: report.id))
        store.delete(report.id)
        #expect(store.isSaved(nil, as: report.id))
    }

    @Test func aTaskWhoseWriteFailedIsNotSaved() throws {
        let store = PlannerStore(url: url)
        let report = task("Report", on: today, at: 600)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        store.save(report)
        #expect(store.tasks(on: today) == [report])
        #expect(!store.canWrite)
        #expect(!store.isSaved(report, as: report.id))
        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        store.save(report)
        #expect(store.canWrite)
        #expect(store.isSaved(report, as: report.id))
    }

    @Test(arguments: [true, false])
    func aRefusedChangeIsNotSaved(isDeletion: Bool) throws {
        let report = task("Report", on: today, at: 600)
        PlannerStore(url: url).save(report)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZTASKRECORD RENAME TO ZHIDDEN", on: url)
        let call = task("Call", on: today, at: 700)
        let expected = isDeletion ? nil : call
        let id = isDeletion ? report.id : call.id
        if isDeletion { store.delete(id) } else { store.save(call) }
        #expect(!store.isSaved(expected, as: id))
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZTASKRECORD", on: url)
        #expect(!store.isSaved(expected, as: id))
        #expect(store.canWrite)
    }

    @Test func aRunningSessionDoesNotHideAnUnreadTotal() throws {
        let day = WorshipDay(id: today.id)
        let running = stretch(seconds: 60)
        let store = PlannerStore(url: url)
        try runSQL("ALTER TABLE ZFOCUSRECORD RENAME TO ZHIDDEN", on: url)
        store.save(running, nil, on: day)
        #expect(store.focusSeconds(on: day, without: running.id) == 0)
        #expect(!store.hasReadFocus(on: day))
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZFOCUSRECORD", on: url)
        #expect(store.focusSeconds(on: day) == 60)
        #expect(store.hasReadFocus(on: day))
    }

    @Test func aFileFromANewerVersionIsLeftUntouched() throws {
        PlannerStore(url: url).save(task("Report", on: today, at: 600))
        let label = "\(PlannerSchema.versionIdentifier.major + 1).0.0"
        var metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        metadata[NSStoreModelVersionIdentifiersKey] = [label]
        try NSPersistentStoreCoordinator.setMetadata(metadata, type: .sqlite, at: url)
        try runSQL("PRAGMA wal_checkpoint(TRUNCATE)", on: url)
        let before = try Data(contentsOf: url)

        let store = PlannerStore(url: url)
        #expect(!store.isSaving)
        let call = task("Call", on: today, at: 660)
        store.save(call)
        #expect(store.tasks(on: today) == [call])
        #expect(!store.isSaving)
        #expect(try Data(contentsOf: url) == before)
    }

    @Test func changesReachWhoeverReadThem() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        let now = today.start(in: calendar)
        let store = PlannerStore(url: url)
        var report = task("Report", on: today, at: 600)
        #expect(isNotified { store.tasks(on: today) } when: { store.save(report) })
        #expect(isNotified { store.shownTasks(on: today, at: now, in: calendar) } when: {
            store.setDone(true, report.id)
        })
        report.day = tomorrow
        #expect(isNotified { store.tasks(on: tomorrow) } when: { store.save(report) })
        #expect(isNotified { store.tasks(on: tomorrow) } when: { store.delete(report.id) })

        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        #expect(isNotified { store.isSaving } when: { store.save(report) })
    }

    private func apply(_ change: PlannerChange, to task: PlannedTask, in store: PlannerStore) -> [PlannedTask] {
        var task = task
        switch change {
        case .save:
            task.name = "Review"
            store.save(task)
        case .move:
            task.day = tomorrow
            store.save(task)
        case .done:
            task.isDone = true
            store.setDone(true, task.id)
        case .delete:
            store.delete(task.id)
            return []
        }
        return [task]
    }

    private func stretch(id: UUID = UUID(), seconds: Int) -> FocusSession.Stretch {
        FocusSession.Stretch(id: id, startedAt: .now, taskName: nil, seconds: seconds)
    }

    private func task(_ name: String, on day: CivilDay, at startMinute: Int) -> PlannedTask {
        PlannedTask(id: UUID(), name: name, day: day, startMinute: startMinute, minutes: 60, isDone: false)
    }
}

enum PlannerChange: CaseIterable, Sendable {
    case save, move, done, delete
}
