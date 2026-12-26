import Foundation
import Testing
@testable import SakinaKit

@MainActor
final class DayHistoryTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "DayHistoryTests-\(UUID().uuidString)")
    private let today = WorshipDay(id: "2027-01-15")
    private var yesterday: WorshipDay { today.adding(-1) }

    private var worshipURL: URL { folder.appending(path: "Worship.store") }
    private var plannerURL: URL { folder.appending(path: "Planner.store") }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aDayGathersBothStores() throws {
        let (worship, planner) = stores()
        for prayer in [SakinaPrayer.isha, .fajr, .maghrib, .asr] {
            worship.toggle(prayer, on: yesterday)
        }
        worship.toggle(.witr, on: yesterday)
        worship.toggle(.beforeFajr, on: yesterday)
        let charity = try addExtra("Charity", to: worship)
        let fasting = try addExtra("Fasting", to: worship)
        _ = try addExtra("Visit", to: worship)
        worship.toggle(extra: fasting.id, on: yesterday)
        worship.toggle(extra: charity.id, on: yesterday)
        worship.setQuranPages(4, on: yesterday)
        worship.setTasbeeh(tasbeeh(taps: 40), on: yesterday)
        let report = task("Report", on: yesterday, at: 600, isDone: true)
        let call = task("Call", on: yesterday, at: 540)
        planner.save(report)
        planner.save(call)
        planner.save(task("Other day", on: today, at: 540))
        planner.save(stretch(seconds: 1500), nil, on: yesterday)
        let reading = try addHabit("Reading", on: yesterday, to: planner)
        let walking = try addHabit("Walking", on: yesterday, to: planner)
        planner.toggleHabit(walking.id, on: yesterday, today: today)

        for (worship, planner) in [(worship, planner), stores()] {
            let day = DayHistory(yesterday, worship: worship, planner: planner)
            #expect(day.day == yesterday)
            #expect(day.prayers == [.fajr, .asr, .maghrib, .isha])
            #expect(day.sunnah == [.beforeFajr, .witr])
            #expect(day.extras == [charity, fasting])
            #expect(day.quranPages == 4)
            #expect(day.tasbeeh == 40)
            #expect(day.tasks == [call, report])
            #expect(day.focusSeconds == 1500)
            #expect(day.habits == [reading, walking])
            #expect(day.doneHabits == [walking.id])
            #expect(!day.isEmpty)
        }
    }

    @Test func removedItemsKeepTheirNamesOnOldDays() throws {
        let (worship, planner) = stores()
        let extras = try ["Later", "Same day", "Unmarked"].map { try addExtra($0, to: worship) }
        let habits = try ["Later", "Same day", "Unmarked"].map { try addHabit($0, on: yesterday, to: planner) }
        for index in 0...1 {
            worship.toggle(extra: extras[index].id, on: yesterday)
            planner.toggleHabit(habits[index].id, on: yesterday, today: today)
        }
        worship.removeExtra(extras[0].id, from: today)
        planner.removeHabit(habits[0].id, from: today)
        for index in 1...2 {
            worship.removeExtra(extras[index].id, from: yesterday)
            planner.removeHabit(habits[index].id, from: yesterday)
        }

        for (worship, planner) in [(worship, planner), stores()] {
            let day = DayHistory(yesterday, worship: worship, planner: planner)
            #expect(day.extras == Array(extras[...1]))
            #expect(day.habits == Array(habits[...1]))
            #expect(day.doneHabits == Set(habits[...1].map(\.id)))
            #expect(DayHistory(today, worship: worship, planner: planner).habits.isEmpty)
        }
    }

    @Test func historyBeginsWithTheFirstRecord() {
        let (worship, planner) = stores()
        worship.toggle(.fajr, on: today.adding(-3))
        worship.toggle(.fajr, on: today.adding(-12))
        #expect(firstDay(worship, planner) == today.adding(-12))
        planner.save(task("Report", on: today.adding(-20), at: 600))
        planner.save(task("Call", on: today.adding(-2), at: 600))
        #expect(firstDay(worship, planner) == today.adding(-20))
        worship.setQuranPages(2, on: today.adding(-30))
        #expect(firstDay(worship, planner) == today.adding(-30))
        planner.save(stretch(seconds: 60), nil, on: today.adding(-40))
        for (worship, planner) in [(worship, planner), stores()] {
            #expect(worship.firstDay == today.adding(-30))
            #expect(planner.firstDay == today.adding(-40))
            #expect(firstDay(worship, planner) == today.adding(-40))
        }
    }

    @Test func aMarkedHabitBeginsHistory() throws {
        let (worship, planner) = stores()
        let habit = try addHabit("Reading", on: today, to: planner)
        planner.toggleHabit(habit.id, on: today.adding(-5), today: today)
        for planner in [planner, stores().1] {
            #expect(firstDay(worship, planner) == today.adding(-5))
        }
    }

    @Test func futureTasksDoNotExtendHistory() {
        let (worship, planner) = stores()
        planner.save(task("Trip", on: today.adding(7), at: 600))
        #expect(firstDay(worship, planner) == today)
    }

    @Test func aNewUserHasNoEarlierDay() {
        let (worship, planner) = stores()
        #expect(worship.firstDay == nil)
        #expect(planner.firstDay == nil)
        #expect(firstDay(worship, planner) == today)
    }

    @Test func aDayWithNothingIsEmpty() throws {
        let (worship, planner) = stores()
        let habit = try addHabit("Reading", on: yesterday, to: planner)
        _ = try addExtra("Charity", to: worship)
        let day = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(day.habits == [habit])
        #expect(day.isEmpty)
        #expect(firstDay(worship, planner) == today)
    }

    @Test(arguments: DayPart.allCases)
    func anyPartFillsADay(part: DayPart) throws {
        let (worship, planner) = stores()
        switch part {
        case .prayer: worship.toggle(.fajr, on: yesterday)
        case .sunnah: worship.toggle(.duha, on: yesterday)
        case .extra: worship.toggle(extra: try addExtra("Charity", to: worship).id, on: yesterday)
        case .pages: worship.setQuranPages(1, on: yesterday)
        case .tasbeeh: worship.setTasbeeh(tasbeeh(taps: 1), on: yesterday)
        case .task: planner.save(task("Report", on: yesterday, at: 600))
        case .focus: planner.save(stretch(seconds: 60), nil, on: yesterday)
        case .habit:
            planner.toggleHabit(try addHabit("Reading", on: today, to: planner).id, on: yesterday, today: today)
        }
        #expect(!DayHistory(yesterday, worship: worship, planner: planner).isEmpty)
        #expect(firstDay(worship, planner) == yesterday)
    }

    @Test func clearedMarksDoNotExtendHistory() throws {
        let (worship, planner) = stores()
        let habit = try addHabit("Reading", on: yesterday, to: planner)
        let extra = try addExtra("Charity", to: worship)
        for _ in 0..<2 {
            worship.toggle(.fajr, on: yesterday)
            worship.toggle(.witr, on: yesterday)
            worship.toggle(extra: extra.id, on: yesterday)
            planner.toggleHabit(habit.id, on: yesterday, today: today)
        }
        worship.setQuranPages(3, on: yesterday)
        worship.setQuranPages(0, on: yesterday)
        worship.setTasbeeh(Tasbeeh(target: .hundred), on: yesterday)
        worship.setCounts(["a": 1], in: .morning, after: nil, on: yesterday)
        let deleted = task("Report", on: yesterday, at: 600)
        planner.save(deleted)
        planner.delete(deleted.id)

        for (worship, planner) in [(worship, planner), stores()] {
            #expect(DayHistory(yesterday, worship: worship, planner: planner).isEmpty)
            #expect(worship.firstDay == nil)
            #expect(planner.firstDay == nil)
            #expect(firstDay(worship, planner) == today)
        }
    }

    @Test(arguments: [19, 20, 45])
    func manyClearedDaysAreSkipped(count: Int) {
        let (worship, planner) = stores()
        for offset in 1...count {
            worship.setQuranPages(0, on: today.adding(-offset - 1))
        }
        #expect(worship.firstDay == nil)
        worship.toggle(.fajr, on: yesterday)
        #expect(firstDay(worship, planner) == yesterday)
    }

    @Test func changesNotSavedYetCount() throws {
        let day = today.adding(-3)
        let (first, second) = stores()
        let habit = try addHabit("Reading", on: day, to: second)
        first.toggle(.fajr, on: day)
        second.toggleHabit(habit.id, on: day, today: today)
        let early = task("Early", on: today.adding(-9), at: 600)
        second.save(early)

        let (worship, planner) = stores()
        for url in [worshipURL, plannerURL] {
            try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        }
        worship.toggle(.fajr, on: day)
        #expect(worship.firstDay == nil)
        worship.toggle(.dhuhr, on: yesterday)
        #expect(worship.firstDay == yesterday)
        planner.delete(early.id)
        #expect(planner.firstDay == day)
        planner.toggleHabit(habit.id, on: day, today: today)
        #expect(planner.firstDay == nil)
        planner.save(stretch(seconds: 60), nil, on: yesterday)
        #expect(planner.firstDay == yesterday)
        let earlier = task("Earlier", on: today.adding(-2), at: 600)
        planner.save(earlier)
        #expect(planner.firstDay == today.adding(-2))
        #expect(!worship.isSaving)
        #expect(!planner.isSaving)

        for url in [worshipURL, plannerURL] {
            try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        }
        worship.toggle(.asr, on: yesterday)
        planner.saveWaitingChanges()
        let (savedWorship, savedPlanner) = stores()
        #expect(savedWorship.firstDay == yesterday)
        #expect(savedWorship.summary(of: yesterday).prayers == [.dhuhr, .asr])
        #expect(savedPlanner.firstDay == today.adding(-2))
        #expect(savedPlanner.focusSeconds(on: yesterday) == 60)
    }

    @Test func anUnreadableRecordKeepsUnsavedDays() throws {
        let (worship, planner) = stores()
        let habit = try addHabit("Reading", on: yesterday, to: planner)
        _ = worship.summary(of: yesterday)
        let days = (1...3).map { today.adding(-$0) }
        for day in days {
            _ = planner.tasks(on: CivilDay(id: day.id))
            _ = planner.focusSeconds(on: day)
            _ = planner.markedHabits(on: day)
        }
        let tables = [(worshipURL, "ZDAYRECORD")]
            + ["ZTASKRECORD", "ZFOCUSRECORD", "ZHABITDAYRECORD"].map { (plannerURL, $0) }
        for (url, table) in tables {
            try runSQL("ALTER TABLE \(table) RENAME TO \(table)HIDDEN", on: url)
        }

        worship.toggle(.fajr, on: yesterday)
        #expect(!worship.isSaving)
        #expect(worship.firstDay == yesterday)
        planner.toggleHabit(habit.id, on: days[0], today: today)
        #expect(!planner.isSaving)
        #expect(planner.firstDay == days[0])
        planner.save(stretch(seconds: 60), nil, on: days[1])
        #expect(planner.firstDay == days[1])
        planner.save(task("Report", on: days[2], at: 600))
        #expect(planner.firstDay == days[2])
    }

    @Test func anExtraRemovedOnTheDayKeepsItsPlace() throws {
        let (worship, planner) = stores()
        let extras = try ["Visit", "Charity", "Alms"].map { try addExtra($0, to: worship) }
        for extra in extras {
            worship.toggle(extra: extra.id, on: yesterday)
        }
        worship.removeExtra(extras[0].id, from: yesterday)
        worship.removeExtra(extras[1].id, from: today)
        for worship in [worship, stores().0] {
            #expect(DayHistory(yesterday, worship: worship, planner: planner).extras == extras)
        }
    }

    @Test func anUnknownExtraDoesNotFillADay() {
        let (worship, planner) = stores()
        worship.toggle(extra: UUID(), on: yesterday)
        #expect(DayHistory(yesterday, worship: worship, planner: planner).isEmpty)
        #expect(firstDay(worship, planner) == today)
    }

    @Test func aHabitShowsFromTheDayItWasAdded() throws {
        let (worship, planner) = stores()
        let reading = try addHabit("Reading", on: yesterday, to: planner)
        let walking = try addHabit("Walking", on: today, to: planner)
        planner.toggleHabit(walking.id, on: today.adding(-2), today: today)
        for planner in [planner, stores().1] {
            let days = (-3...0).map { DayHistory(today.adding($0), worship: worship, planner: planner) }
            #expect(days.map(\.habits) == [[], [walking], [reading], [reading, walking]])
            #expect(days.map(\.doneHabits) == [[], [walking.id], [], []])
        }
    }

    @Test func readingADayWritesNothing() throws {
        do {
            let (worship, planner) = stores()
            worship.toggle(.fajr, on: yesterday)
            planner.save(task("Report", on: yesterday, at: 600))
            planner.toggleHabit(try addHabit("Reading", on: yesterday, to: planner).id, on: yesterday, today: today)
        }
        let (worship, planner) = stores()
        let before = try bytes()
        for offset in -3...1 {
            _ = DayHistory(today.adding(offset), worship: worship, planner: planner)
        }
        #expect(firstDay(worship, planner) == yesterday)
        #expect(try bytes() == before)
        worship.toggle(.dhuhr, on: yesterday)
        #expect(try bytes() != before)
    }

    @Test func readingADayDoesNotExtendHistory() {
        let (worship, planner) = stores()
        _ = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(firstDay(worship, planner) == today)
    }

    @Test(arguments: [true, false])
    func oneBrokenStoreLeavesTheOther(isWorshipBroken: Bool) throws {
        let report = task("Report", on: yesterday, at: 600)
        do {
            let (worship, planner) = stores()
            worship.toggle(.fajr, on: yesterday)
            planner.save(report)
        }
        let broken = isWorshipBroken ? worshipURL : plannerURL
        for suffix in ["-wal", "-shm"] {
            try? FileManager.default.removeItem(atPath: broken.path + suffix)
        }
        try Data("not a database".utf8).write(to: broken)

        let (worship, planner) = stores()
        #expect(worship.isSaving != isWorshipBroken)
        #expect(planner.isSaving == isWorshipBroken)
        let day = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(day.prayers == (isWorshipBroken ? [] : [.fajr]))
        #expect(day.tasks == (isWorshipBroken ? [report] : []))
        #expect(!day.isEmpty)
        #expect(firstDay(worship, planner) == yesterday)
    }

    @Test(arguments: UnreadableTable.allCases)
    func aPartThatCannotBeReadIsNotEmpty(table: UnreadableTable) throws {
        try fillYesterday()
        let (worship, planner) = stores()
        try rename(table.rawValue, to: "ZHIDDEN", in: table)

        let broken = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(broken.unreadParts == [table.part])
        #expect(!broken.isEmpty)
        #expect(broken.prayers == (table == .worship ? [] : [.fajr]))
        #expect(broken.tasks.count == (table == .tasks ? 0 : 1))
        #expect(broken.focusSeconds == (table == .focus ? 0 : 60))
        #expect(broken.doneHabits.count == (table == .habitDays ? 0 : 1))
        #expect(!(worship.isSaving(on: yesterday) && planner.isSaving))

        try rename("ZHIDDEN", to: table.rawValue, in: table)
        #expect(DayHistory.unreadParts(on: yesterday, worship: worship, planner: planner) == [table.part])
        #expect(worship.isSaving(on: yesterday) && planner.isSaving)
        #expect(DayHistory.unreadParts(on: yesterday, worship: worship, planner: planner).isEmpty)
        #expect(broken.unreadParts == [table.part])
        let whole = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(whole.unreadParts.isEmpty)
        #expect(whole == DayHistory(yesterday, worship: stores().0, planner: stores().1))
    }

    @Test(arguments: UnreadableTable.allCases)
    func anEmptyDayThatCannotBeReadIsNotEmpty(table: UnreadableTable) throws {
        let (worship, planner) = stores()
        try rename(table.rawValue, to: "ZHIDDEN", in: table)
        #expect(!DayHistory(yesterday, worship: worship, planner: planner).isEmpty)
        try rename("ZHIDDEN", to: table.rawValue, in: table)
        let read = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(read.isEmpty && read.unreadParts.isEmpty)
    }

    @Test func eachPartIsReadAgainWhileAnotherStaysUnreadable() throws {
        try fillYesterday()
        let (worship, planner) = stores()
        for table in UnreadableTable.allCases {
            try rename(table.rawValue, to: table.rawValue + "HIDDEN", in: table)
        }
        #expect(DayHistory(yesterday, worship: worship, planner: planner).unreadParts == Set(DayHistory.Part.allCases))
        for table in UnreadableTable.allCases where table != .tasks {
            try rename(table.rawValue + "HIDDEN", to: table.rawValue, in: table)
        }
        #expect(worship.isSaving(on: yesterday))
        #expect(!planner.isSaving)
        #expect(DayHistory.unreadParts(on: yesterday, worship: worship, planner: planner) == [.tasks])
    }

    @Test func aFailedWriteLeavesWhatWasReadReadable() throws {
        try fillYesterday()
        let (worship, planner) = stores()
        let saved = DayHistory(yesterday, worship: worship, planner: planner)
        for url in [worshipURL, plannerURL] {
            try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        }
        worship.toggle(.dhuhr, on: today)
        planner.save(task("Call", on: today, at: 600))
        #expect(!worship.isSaving && !planner.isSaving)
        #expect(DayHistory(yesterday, worship: worship, planner: planner) == saved)
        let earlier = DayHistory(today.adding(-2), worship: worship, planner: planner)
        #expect(earlier.unreadParts.isEmpty && earlier.isEmpty)
    }

    @Test(arguments: [true, false])
    func aStoreThatCouldNotBeOpenedHasReadNothing(isWorshipBroken: Bool) throws {
        try fillYesterday()
        let (url, table) = isWorshipBroken ? (worshipURL, "ZEXTRAWORSHIPRECORD") : (plannerURL, "ZHABITRECORD")
        try runSQL("DROP TABLE \(table)", on: url)
        let (worship, planner) = stores()
        let unread: Set<DayHistory.Part> = isWorshipBroken ? [.worship] : [.tasks, .focus, .habits]
        #expect(DayHistory(yesterday, worship: worship, planner: planner).unreadParts == unread)

        worship.toggle(.asr, on: yesterday)
        let report = task("Call", on: yesterday, at: 700)
        planner.save(report)
        let day = DayHistory(yesterday, worship: worship, planner: planner)
        #expect(day.unreadParts == unread)
        #expect(day.prayers.contains(.asr))
        #expect(day.tasks.contains(report))
    }

    @Test func readingAnUnreadPartNotifiesNobody() throws {
        let (worship, planner) = stores()
        let tables = UnreadableTable.allCases
        for table in tables {
            try rename(table.rawValue, to: table.rawValue + "HIDDEN", in: table)
        }
        func read() -> DayHistory { DayHistory(yesterday, worship: worship, planner: planner) }
        #expect(!isNotified(reading: read) { _ = read() })
        for table in tables {
            try rename(table.rawValue + "HIDDEN", to: table.rawValue, in: table)
        }
        #expect(!isNotified(reading: { planner.revision + worship.revision }) { _ = read() })
    }

    @Test func changesReachWhoeverReadADay() throws {
        let (worship, planner) = stores()
        func read() -> DayHistory { DayHistory(yesterday, worship: worship, planner: planner) }
        #expect(isNotified(reading: read) { worship.toggle(.fajr, on: yesterday) })
        #expect(isNotified(reading: read) { planner.save(task("Report", on: yesterday, at: 600)) })
        #expect(isNotified { worship.firstDay } when: { worship.toggle(.fajr, on: today.adding(-2)) })
        #expect(isNotified { planner.firstDay } when: { planner.save(task("Call", on: today.adding(-2), at: 600)) })
        let extra = try addExtra("Charity", to: worship)
        worship.toggle(extra: extra.id, on: yesterday)
        #expect(isNotified(reading: read) { worship.renameExtra(extra.id, to: "Alms") })
        #expect(read().extras.map(\.name) == ["Alms"])
    }

    private func fillYesterday() throws {
        let (worship, planner) = stores()
        worship.toggle(.fajr, on: yesterday)
        planner.save(task("Report", on: yesterday, at: 600))
        planner.save(stretch(seconds: 60), nil, on: yesterday)
        planner.toggleHabit(try addHabit("Reading", on: yesterday, to: planner).id, on: yesterday, today: today)
    }

    private func rename(_ name: String, to newName: String, in table: UnreadableTable) throws {
        let url = table == .worship ? worshipURL : plannerURL
        try runSQL("ALTER TABLE \(name) RENAME TO \(newName)", on: url)
    }

    private func stores() -> (WorshipStore, PlannerStore) {
        (WorshipStore(url: worshipURL), PlannerStore(url: plannerURL))
    }

    private func firstDay(_ worship: WorshipStore, _ planner: PlannerStore) -> WorshipDay {
        DayHistory.firstDay(worship: worship, planner: planner, today: today)
    }

    private func bytes() throws -> [Data] {
        try [worshipURL, plannerURL].flatMap { url in
            try ["", "-wal"].map { try Data(contentsOf: URL(filePath: url.path + $0)) }
        }
    }

    private func addExtra(_ name: String, to store: WorshipStore) throws -> ExtraWorship {
        store.addExtra(name: name, on: yesterday)
        return try #require(store.extras(on: yesterday).last)
    }

    private func addHabit(_ name: String, on day: WorshipDay, to store: PlannerStore) throws -> Habit {
        store.addHabit(name: name, color: .blue, on: day)
        return try #require(store.habits(on: day).last)
    }

    private func task(_ name: String, on day: WorshipDay, at startMinute: Int, isDone: Bool = false) -> PlannedTask {
        PlannedTask(
            id: UUID(), name: name, day: CivilDay(id: day.id), startMinute: startMinute, minutes: 60, isDone: isDone
        )
    }

    private func stretch(seconds: Int) -> FocusSession.Stretch {
        FocusSession.Stretch(id: UUID(), startedAt: .now, taskName: nil, seconds: seconds)
    }

    private func tasbeeh(taps: Int) -> Tasbeeh {
        var tasbeeh = Tasbeeh(target: .thirtyThree)
        for _ in 0..<taps { tasbeeh.tap() }
        return tasbeeh
    }
}

enum DayPart: CaseIterable, Sendable {
    case prayer, sunnah, extra, pages, tasbeeh, task, focus, habit
}

enum UnreadableTable: String, CaseIterable, Sendable {
    case worship = "ZDAYRECORD"
    case tasks = "ZTASKRECORD"
    case focus = "ZFOCUSRECORD"
    case habitDays = "ZHABITDAYRECORD"

    var part: DayHistory.Part {
        switch self {
        case .worship: .worship
        case .tasks: .tasks
        case .focus: .focus
        case .habitDays: .habits
        }
    }
}
