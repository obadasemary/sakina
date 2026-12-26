import CoreData
import Foundation
import SwiftData
import Testing
@testable import SakinaKit

private let fixtureFolder = ProcessInfo.processInfo.environment["STORE_FIXTURE_FOLDER"]

@MainActor
final class StoreFixtureTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "StoreFixtureTests-\(UUID().uuidString)")
    private let yesterday = WorshipDay(id: "2027-01-14")
    private let today = WorshipDay(id: "2027-01-15")
    private let tomorrow = WorshipDay(id: "2027-01-16")

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test(.enabled(if: fixtureFolder != nil))
    func writesWorshipFixture() throws {
        let url = URL(filePath: try #require(fixtureFolder)).appending(path: "Worship-1.0.0.store")
        try #require(!FileManager.default.fileExists(atPath: url.path))
        let adhkar = try customAdhkar()
        let store = WorshipStore(url: url)

        store.addExtra(name: "Charity", on: yesterday)
        store.addExtra(name: "Fasting", on: yesterday)
        let extras = store.extras(on: yesterday)
        try #require(extras.count == 2)
        store.removeExtra(extras[0].id, from: today)
        store.saveCustomDhikr(adhkar[1], on: yesterday)
        store.saveCustomDhikr(adhkar[0], on: yesterday)
        store.moveCustomDhikr(adhkar[0].id, by: -1, on: yesterday)
        store.removeCustomDhikr(adhkar[1].id, from: tomorrow)

        store.toggle(.fajr, on: yesterday)
        store.toggle(.isha, on: yesterday)
        store.toggle(.witr, on: yesterday)
        store.toggle(extra: extras[0].id, on: yesterday)
        store.setQuranPages(7, on: yesterday)
        store.setTasbeeh(tasbeeh(.hundred, tapsBeforeReset: 1, tapsAfter: 2), on: yesterday)
        store.setCounts(["m1": 2], in: .morning, after: nil, on: yesterday)

        store.toggle(.dhuhr, on: today)
        store.toggle(.beforeFajr, on: today)
        store.toggle(.duha, on: today)
        store.toggle(extra: extras[1].id, on: today)
        store.setQuranPages(3, on: today)
        store.setTasbeeh(tasbeeh(.thirtyThree, tapsBeforeReset: 0, tapsAfter: 5), on: today)
        store.setCounts(["p1": 3], in: .afterPrayer, after: .dhuhr, on: today)
        store.setCounts(["e1": 1, "e2": 4], in: .evening, after: nil, on: today)
        #expect(store.isSaving)
    }

    @Test func opensTheWorshipStoreOfPhase2() throws {
        let url = try copy(of: "Worship-1.0.0")
        do {
            let store = WorshipStore(url: url)
            try expectFixture(in: store, todayPrayers: [.dhuhr])
            store.toggle(.asr, on: today)
            #expect(store.isSaving)
        }
        try expectFixture(in: WorshipStore(url: url), todayPrayers: [.dhuhr, .asr])
    }

    @Test(.enabled(if: fixtureFolder != nil))
    func writesPlannerFixture() throws {
        let url = URL(filePath: try #require(fixtureFolder)).appending(path: "Planner-3.0.0.store")
        try #require(!FileManager.default.fileExists(atPath: url.path))
        do {
            let store = PlannerStore(url: url)
            try plannedTasks().forEach(store.save)
            for (day, stretch) in try focusStretches() {
                store.save(stretch, nil, on: day)
            }
            var now = NotchMoment(date: focusStart, awakeTime: 1000)
            let tracker = tracker(on: store) { now }
            func pass(minutes: Double) {
                now = NotchMoment(
                    date: now.date.addingTimeInterval(minutes * 60), awakeTime: now.awakeTime + minutes * 60
                )
            }
            tracker.start(.pomodoro(focusLengths), taskName: "كتابة التقرير")
            pass(minutes: 36)
            #expect(tracker.advance().map(\.ending) == [.focus, .shortBreak])
            tracker.startNextFocus()
            pass(minutes: 10)
            tracker.pause()

            for sample in [reading, walking, water] {
                store.addHabit(name: sample.name, color: sample.color, on: sample.addedOn)
                let habit = try #require(store.habits(on: today).last)
                for day in sample.marked {
                    store.toggleHabit(habit.id, on: day, today: day)
                }
            }
            let habits = store.habits(on: today)
            store.moveHabit(habits[2].id, by: -1, on: today)
            store.removeHabit(habits[1].id, from: yesterday)
            #expect(store.isSaving)
        }
        try runSQL("PRAGMA wal_checkpoint(TRUNCATE)", on: url)
        for suffix in ["-wal", "-shm"] where FileManager.default.fileExists(atPath: url.path + suffix) {
            try FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    @Test func opensThePlannerStoreOfPhase4b() throws {
        let url = try copy(of: "Planner-1.0.0")
        var tasks = try plannedTasks()
        do {
            let store = PlannerStore(url: url)
            expectTasks(tasks, in: store)
            store.setDone(true, tasks[2].id)
            tasks[2].isDone = true
            #expect(store.isSaving)
        }
        let added = PlannedTask(
            id: UUID(), name: "Call", day: CivilDay(id: "2027-01-16"), startMinute: 600, minutes: 15, isDone: false
        )
        let store = PlannerStore(url: url)
        expectTasks(tasks, in: store)
        store.delete(tasks[4].id)
        store.save(added)
        tasks[4] = added
        expectTasks(tasks, in: PlannerStore(url: url))
    }

    @Test func opensThePlannerStoreOfPhase4c() throws {
        let url = try copy(of: "Planner-2.0.0")
        let tasks = try plannedTasks()
        let stretches = try focusStretches()
        let dayBefore = yesterday.adding(-1)
        var now = NotchMoment(date: focusStart.addingTimeInterval(86_400), awakeTime: 5)
        do {
            let store = PlannerStore(url: url)
            expectTasks(tasks, in: store)
            #expect([dayBefore, yesterday, today, tomorrow].map(store.focusSeconds) == [2700, 5400, 3300, 0])

            let tracker = tracker(on: store) { now }
            #expect(tracker.restore().isEmpty)
            let session = try #require(tracker.session)
            #expect(session.mode == .pomodoro(focusLengths))
            #expect(session.phase == .focus)
            #expect(session.round == 2)
            #expect(session.isPaused)
            #expect(session.taskName == "كتابة التقرير")
            #expect(session.remaining(at: now) == 1200)
            #expect(tracker.focusSeconds(on: today) == 3300)

            tracker.resume()
            now = NotchMoment(date: now.date.addingTimeInterval(1200), awakeTime: now.awakeTime + 1200)
            let events = tracker.advance()
            #expect(events.map(\.ending) == [.focus])
            #expect(events.map(\.stretch?.seconds) == [1200])
            #expect(tracker.session?.phase == .shortBreak)
            #expect(store.isSaving)
        }
        let store = PlannerStore(url: url)
        expectTasks(tasks, in: store)
        #expect([dayBefore, yesterday, today, tomorrow].map(store.focusSeconds) == [2700, 5400, 3300, 1200])
        #expect(store.savedSession?.session.round == 2)

        let file = StoreFile(PlannerSchema.self, migrations: PlannerMigrations.self, url: url) { _ in }
        let records = try ModelContext(file.container).fetch(
            FetchDescriptor<PlannerSchema.FocusRecord>(sortBy: [SortDescriptor(\.startedAt)])
        )
        #expect(records.map(\.day) == [dayBefore.id, yesterday.id, today.id, today.id, today.id, tomorrow.id])
        #expect(records.prefix(3).map(\.id) == stretches.map(\.stretch.id))
        #expect(records.map(\.seconds) == [2700, 5400, 900, 1800, 600, 1200])
        #expect(records.map(\.taskName) == [
            "Reading", nil, "Code review", "كتابة التقرير", "كتابة التقرير", "كتابة التقرير",
        ])
        #expect(records.map(\.startedAt) == stretches.map(\.stretch.startedAt) + [
            focusStart, focusStart.addingTimeInterval(2160), focusStart.addingTimeInterval(86_400),
        ])
    }

    @Test func opensThePlannerStoreOfPhase4d() throws {
        let url = try copy(of: "Planner-3.0.0")
        let tasks = try plannedTasks()
        let focusDays = [yesterday.adding(-1), yesterday, today, tomorrow]
        let paused: SavedFocusSession
        let added: Habit
        do {
            let store = PlannerStore(url: url)
            expectTasks(tasks, in: store)
            #expect(focusDays.map(store.focusSeconds) == [2700, 5400, 3300, 0])
            paused = try #require(store.savedSession)
            #expect(paused.session.mode == .pomodoro(focusLengths))
            #expect(paused.session.phase == .focus)
            #expect(paused.session.round == 2)
            #expect(paused.session.isPaused)
            #expect(paused.session.taskName == "كتابة التقرير")
            #expect(paused.session.remaining(at: NotchMoment(date: focusStart, awakeTime: 5)) == 1200)
            try expectHabits([reading, water, walking], on: yesterday.adding(-1), in: store)
            try expectHabits([reading, water], on: today, in: store)

            let first = try #require(store.habits(on: today).first)
            store.toggleHabit(first.id, on: tomorrow, today: tomorrow)
            #expect(store.history(of: first.id, today: tomorrow)?.currentStreak == 6)
            store.addHabit(name: "Early sleep", color: .teal, on: tomorrow)
            added = try #require(store.habits(on: tomorrow).last)
            #expect(store.isSaving)
        }
        let store = PlannerStore(url: url)
        expectTasks(tasks, in: store)
        #expect(focusDays.map(store.focusSeconds) == [2700, 5400, 3300, 0])
        #expect(store.savedSession == paused)
        let habits = store.habits(on: yesterday.adding(-1))
        #expect(habits.map(\.name) == [reading, water, walking].map(\.name) + [added.name])
        #expect(store.habits(on: tomorrow) == [habits[0], habits[1], added])
        #expect(store.markedHabits(on: tomorrow) == [habits[0].id])

        let file = StoreFile(PlannerSchema.self, migrations: PlannerMigrations.self, url: url) { _ in }
        let context = ModelContext(file.container)
        #expect(try context.fetchCount(FetchDescriptor<PlannerSchema.FocusRecord>()) == 5)
        let records = try context.fetch(
            FetchDescriptor<PlannerSchema.HabitRecord>(sortBy: [SortDescriptor(\.position)])
        )
        #expect(records.map(\.id) == habits.map(\.id))
        #expect(records.map(\.color) == ["green", "indigo", "pink", "teal"])
        #expect(records.map(\.addedOn) == ["2027-01-06", "2027-01-12", "2027-01-06", "2027-01-16"])
        #expect(records.map(\.hiddenFrom) == [nil, nil, "2027-01-14", nil])
        let days = try context.fetch(
            FetchDescriptor<PlannerSchema.HabitDayRecord>(sortBy: [SortDescriptor(\.day)])
        )
        #expect(days.map(\.day) == (-9...1).map { today.adding($0).id })
        #expect(days[4].habits == [habits[2], habits[1]].map(\.id.uuidString))
        #expect(days[10].habits == [habits[0].id.uuidString])
    }

    @Test func phase4bStoreGainsFocusAndKeepsItsTasks() throws {
        let url = try copy(of: "Planner-1.0.0")
        let tasks = try plannedTasks()
        let stretch = FocusSession.Stretch(
            id: UUID(), startedAt: Date(timeIntervalSinceReferenceDate: 800_000_000), taskName: "Reading", seconds: 1500
        )
        do {
            let store = PlannerStore(url: url)
            expectTasks(tasks, in: store)
            #expect(store.focusSeconds(on: today) == 0)
            #expect(store.savedSession == nil)
            store.save(stretch, nil, on: today)
            #expect(store.isSaving)
        }
        let store = PlannerStore(url: url)
        expectTasks(tasks, in: store)
        #expect(store.focusSeconds(on: today) == 1500)
        let file = StoreFile(PlannerSchema.self, migrations: PlannerMigrations.self, url: url) { _ in }
        let records = try ModelContext(file.container).fetch(FetchDescriptor<PlannerSchema.FocusRecord>())
        #expect(records.map(\.id) == [stretch.id])
        #expect(records.map(\.day) == [today.id])
        #expect(records.map(\.startedAt) == [stretch.startedAt])
        #expect(records.map(\.taskName) == ["Reading"])
    }

    @Test func phase4cStoreGainsHabits() throws {
        let url = try copy(of: "Planner-2.0.0")
        let tasks = try plannedTasks()
        let days = [yesterday.adding(-1), yesterday, today, tomorrow]
        let paused = try sessionOfPhase4c(at: url)
        #expect(paused.session.isPaused)
        let habit: Habit
        do {
            let store = PlannerStore(url: url)
            expectTasks(tasks, in: store)
            #expect(days.map(store.focusSeconds) == [2700, 5400, 3300, 0])
            #expect(store.savedSession == paused)
            #expect(store.habits(on: today).isEmpty)
            store.addHabit(name: "Reading", color: .purple, on: today)
            habit = try #require(store.habits(on: today).first)
            store.toggleHabit(habit.id, on: today, today: today)
            #expect(store.isSaving)
        }
        let store = PlannerStore(url: url)
        expectTasks(tasks, in: store)
        #expect(days.map(store.focusSeconds) == [2700, 5400, 3300, 0])
        #expect(store.savedSession == paused)
        #expect(store.habits(on: today) == [habit])
        #expect(store.markedHabits(on: today) == [habit.id])
    }

    @Test func phase4bStoreGoesThroughBothMigrations() throws {
        let url = try copy(of: "Planner-1.0.0")
        let tasks = try plannedTasks()
        do {
            let store = PlannerStore(url: url)
            expectTasks(tasks, in: store)
            #expect(store.savedSession == nil)
            store.addHabit(name: "Reading", color: .purple, on: today)
        }
        let store = PlannerStore(url: url)
        expectTasks(tasks, in: store)
        #expect(store.habits(on: today).map(\.name) == ["Reading"])
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        #expect(metadata[NSStoreModelVersionIdentifiersKey] as? [String] == ["3.0.0"])
    }

    @Test(arguments: [true, false], [PlannerSchemaV1.self, PlannerSchemaV2.self] as [any VersionedSchema.Type])
    func anEarlierSakinaLeavesANewerFileUntouched(isMigrated: Bool, version: any VersionedSchema.Type) throws {
        let url = isMigrated ? try copy(of: "Planner-1.0.0") : folder.appending(path: "New.store")
        do {
            let store = PlannerStore(url: url)
            store.save(FocusSession.Stretch(id: UUID(), startedAt: .now, taskName: nil, seconds: 60), nil, on: today)
            #expect(store.isSaving)
        }
        try runSQL("PRAGMA wal_checkpoint(TRUNCATE)", on: url)
        let before = try Data(contentsOf: url)

        let task = try #require(plannedTasks().first)
        let old = StoreFile(version, url: url) { context in
            _ = try context.fetch(FetchDescriptor<PlannerSchemaV1.TaskRecord>())
        }
        #expect(!old.isSaving)
        old.save { $0.insert(PlannerSchemaV1.TaskRecord(task)) }
        #expect(!old.isSaving)
        #expect(try Data(contentsOf: url) == before)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 60)
        #expect(PlannerStore(url: url).isSaving)
    }

    @Test func aStoreWhoseSecondListCannotBeReadShowsNeither() throws {
        let url = try copy(of: "Worship-1.0.0")
        try runSQL("ALTER TABLE ZCUSTOMDHIKRRECORD RENAME TO ZHIDDEN", on: url)
        let store = WorshipStore(url: url)
        #expect(store.extras(on: yesterday).isEmpty)
        #expect(store.customAdhkar(on: yesterday).isEmpty)
        #expect(!store.isSaving)
    }

    @Test(arguments: [
        ("Worship-1.0.0", WorshipSchemaV1.self as any VersionedSchema.Type),
        ("Planner-1.0.0", PlannerSchemaV1.self),
        ("Planner-2.0.0", PlannerSchemaV2.self),
        ("Planner-3.0.0", PlannerSchemaV3.self),
    ])
    func theFrozenSchemaStillMatchesItsFixture(name: String, version: any VersionedSchema.Type) throws {
        let fixture = try copy(of: name)
        let new = folder.appending(path: "New.store")
        let schema = Schema(versionedSchema: version)
        _ = try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: new, cloudKitDatabase: .none)
        )
        let frozen = try modelHashes(of: fixture)
        #expect(frozen.count == version.models.count)
        #expect(try modelHashes(of: new) == frozen)
    }

    private func sessionOfPhase4c(at url: URL) throws -> SavedFocusSession {
        let file = StoreFile(PlannerSchemaV2.self, url: url) { _ in }
        try #require(file.isSaving)
        let records = try ModelContext(file.container).fetch(FetchDescriptor<PlannerSchemaV2.FocusStateRecord>())
        return try JSONDecoder().decode(SavedFocusSession.self, from: #require(records.first).data)
    }

    private func modelHashes(of url: URL) throws -> [String: Data] {
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        return try #require(metadata[NSStoreModelVersionHashesKey] as? [String: Data])
    }

    private func expectFixture(in store: WorshipStore, todayPrayers: Set<SakinaPrayer>) throws {
        #expect(store.isSaving)
        #expect(store.isSaving(on: yesterday))
        #expect(store.isSaving(on: today))

        let extras = store.extras(on: yesterday)
        #expect(extras.map(\.name) == ["Charity", "Fasting"])
        let charity = try #require(extras.first)
        let fasting = try #require(extras.last)
        #expect(store.extras(on: today) == [fasting])
        let adhkar = try customAdhkar()
        #expect(store.customAdhkar(on: yesterday) == adhkar)
        #expect(store.customAdhkar(on: today) == adhkar)
        #expect(store.customAdhkar(on: tomorrow) == [adhkar[0]])

        #expect(store.summary(of: yesterday) == DaySummary(
            prayers: [.fajr, .isha], sunnah: [.witr], extras: [charity.id], quranPages: 7,
            tasbeeh: tasbeeh(.hundred, tapsBeforeReset: 1, tapsAfter: 2)
        ))
        #expect(store.counts(in: .morning, after: nil, on: yesterday) == ["m1": 2])
        #expect(store.summary(of: today) == DaySummary(
            prayers: todayPrayers, sunnah: [.beforeFajr, .duha], extras: [fasting.id], quranPages: 3,
            tasbeeh: tasbeeh(.thirtyThree, tapsBeforeReset: 0, tapsAfter: 5)
        ))
        #expect(store.counts(in: .afterPrayer, after: .dhuhr, on: today) == ["p1": 3])
        #expect(store.counts(in: .evening, after: nil, on: today) == ["e1": 1, "e2": 4])
        #expect(store.summary(of: tomorrow) == DaySummary())
    }

    private func expectTasks(_ tasks: [PlannedTask], in store: PlannerStore) {
        for day in ["2027-01-13", "2027-01-14", "2027-01-15", "2027-01-16", "2027-01-17"].map(CivilDay.init(id:)) {
            #expect(store.tasks(on: day) == tasks.filter { $0.day == day })
        }
        #expect(store.isSaving)
    }

    private func expectHabits(_ samples: [HabitSample], on day: WorshipDay, in store: PlannerStore) throws {
        let habits = store.habits(on: day)
        #expect(habits.map(\.name) == samples.map(\.name))
        #expect(habits.map(\.color) == samples.map(\.color))
        for (habit, sample) in zip(habits, samples) {
            let history = try #require(store.history(of: habit.id, today: today))
            #expect((-12...0).map(today.adding).filter { history.cell(on: $0) == .done } == sample.marked)
            #expect(history.cell(on: sample.addedOn.adding(-1)) == .beforeAdded)
            #expect((-12...1).map(today.adding).filter { store.markedHabits(on: $0).contains(habit.id) } == sample.marked)
        }
        #expect(store.isSaving)
    }

    private struct HabitSample {
        let name: String
        let color: HabitColor
        let addedOn: WorshipDay
        let marked: [WorshipDay]
    }

    private var reading: HabitSample {
        HabitSample(
            name: "قراءة", color: .green, addedOn: today.adding(-9),
            marked: [-9, -8, -7, -6, -4, -3, -2, -1, 0].map(today.adding)
        )
    }

    private var walking: HabitSample {
        HabitSample(
            name: "Walking", color: .pink, addedOn: today.adding(-9), marked: [-7, -5, -2].map(today.adding)
        )
    }

    private var water: HabitSample {
        HabitSample(
            name: "Water", color: .indigo, addedOn: today.adding(-3), marked: [-5, -1, 0].map(today.adding)
        )
    }

    private func plannedTasks() throws -> [PlannedTask] {
        try [
            ("Team meeting", "2027-01-14", 600, 45, true),
            ("Reading", "2027-01-14", 1410, 90, false),
            ("كتابة التقرير", "2027-01-15", 660, 90, false),
            ("Code review", "2027-01-15", 810, 60, false),
            ("Workout", "2027-01-16", 0, 1439, false),
        ].enumerated().map { index, task in
            PlannedTask(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-00000000000\(index + 1)")),
                name: task.0, day: CivilDay(id: task.1), startMinute: task.2, minutes: task.3, isDone: task.4
            )
        }
    }

    private let focusLengths = FocusLengths(focus: 30, shortBreak: 6, longBreak: 20)
    private let focusStart = Date(timeIntervalSinceReferenceDate: 821_696_400)

    private func focusStretches() throws -> [(day: WorshipDay, stretch: FocusSession.Stretch)] {
        try [
            (yesterday.adding(-1), -2, "Reading", 2700),
            (yesterday, -1, nil, 5400),
            (today, 0, "Code review", 900),
        ].enumerated().map { index, focus in
            (focus.0, FocusSession.Stretch(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-00000000000\(index + 1)")),
                startedAt: focusStart.addingTimeInterval(TimeInterval(focus.1 * 86_400 - 3600)),
                taskName: focus.2, seconds: focus.3
            ))
        }
    }

    private func tracker(on store: PlannerStore, now: @escaping () -> NotchMoment) -> FocusTracker {
        FocusTracker(store: store, clock: { WorshipClock(scheduler: nil, timeZone: .gmt) }, now: now)
    }

    private func customAdhkar() throws -> [CustomDhikr] {
        [
            CustomDhikr(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001")),
                text: "الحمد لله", count: 33
            ),
            CustomDhikr(
                id: try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002")),
                text: "سبحان الله", count: 100
            ),
        ]
    }

    private func tasbeeh(_ target: TasbeehTarget, tapsBeforeReset: Int, tapsAfter: Int) -> Tasbeeh {
        var tasbeeh = Tasbeeh(target: target)
        for _ in 0..<tapsBeforeReset { tasbeeh.tap() }
        tasbeeh.reset()
        for _ in 0..<tapsAfter { tasbeeh.tap() }
        return tasbeeh
    }

    private func copy(of name: String) throws -> URL {
        let fixture = try #require(Bundle.module.url(
            forResource: name, withExtension: "store", subdirectory: "Fixtures"
        ))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "Copy.store")
        try FileManager.default.copyItem(at: fixture, to: url)
        return url
    }
}
