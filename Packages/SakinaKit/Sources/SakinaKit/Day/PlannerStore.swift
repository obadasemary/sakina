import Foundation
import os
import SwiftData

struct SavedFocusSession: Codable, Equatable {
    private enum CodingKeys: String, CodingKey {
        case session, day, savedAt, awakeTime
    }

    var session: FocusSession
    var day: String
    var savedAt: Date
    var awakeTime: TimeInterval
}

@MainActor @Observable
public final class PlannerStore {
    private typealias TaskRecord = PlannerSchema.TaskRecord
    private typealias FocusRecord = PlannerSchema.FocusRecord
    private typealias FocusStateRecord = PlannerSchema.FocusStateRecord
    private typealias HabitRecord = PlannerSchema.HabitRecord
    private typealias HabitDayRecord = PlannerSchema.HabitDayRecord

    private static let leastFocusSeconds = 60
    private static let markableDaysBack = 7
    private static let log = Logger(subsystem: "SakinaKit", category: "PlannerStore")

    private let file: StoreFile
    @ObservationIgnored private var days: [CivilDay: [PlannedTask]] = [:]
    @ObservationIgnored private var unreadDays: Set<CivilDay> = []
    @ObservationIgnored private var unreadTasks: Set<UUID> = []
    @ObservationIgnored private var unsaved: [UUID: PlannedTask?] = [:]
    @ObservationIgnored private var focus: [WorshipDay: [UUID: Int]] = [:]
    @ObservationIgnored private var unreadFocusDays: Set<WorshipDay> = []
    @ObservationIgnored private var unsavedStretches: [UUID: (stretch: FocusSession.Stretch, day: WorshipDay)] = [:]
    @ObservationIgnored private var unsavedSession: SavedFocusSession??
    @ObservationIgnored private var isSessionUnread = false
    @ObservationIgnored private var habitEntries: [ListEntry<Habit>]
    @ObservationIgnored private var habitDays: [WorshipDay: [String]] = [:]
    @ObservationIgnored private var markedDays: [UUID: Set<WorshipDay>]?
    @ObservationIgnored private var histories: (today: WorshipDay, byHabit: [UUID: HabitHistory])?
    @ObservationIgnored private var unreadHabitDays: Set<WorshipDay> = []
    @ObservationIgnored private var areMarkedDaysUnread = false
    @ObservationIgnored private var unsavedHabits: Set<UUID> = []
    @ObservationIgnored private var unsavedHabitDays: Set<WorshipDay> = []

    public init(url: URL) {
        var habits: [ListEntry<Habit>] = []
        file = StoreFile(PlannerSchema.self, migrations: PlannerMigrations.self, url: url) { context in
            try Self.checkReading(TaskRecord.self, in: context)
            try Self.checkReading(FocusRecord.self, in: context)
            try Self.checkReading(FocusStateRecord.self, in: context)
            try Self.checkReading(HabitDayRecord.self, in: context)
            habits = try context.entries(of: HabitRecord.self)
        }
        habitEntries = habits
    }

    public var revision: Int { file.revision }

    public var isSaving: Bool {
        _ = file.revision
        return canReadUnreadParts() && file.isSaving
    }

    public var canWrite: Bool { file.isSaving }

    public func hasReadTasks(on day: CivilDay) -> Bool {
        _ = file.revision
        return file.isOnDisk && !unreadDays.contains(day) && (try? readTasks(on: day)) != nil
    }

    public func hasReadFocus(on day: WorshipDay) -> Bool {
        _ = file.revision
        return file.isOnDisk && !unreadFocusDays.contains(day) && (try? readFocus(on: day)) != nil
    }

    public func hasReadHabits(on day: WorshipDay) -> Bool {
        _ = file.revision
        return file.isOnDisk && !unreadHabitDays.contains(day) && (try? readHabits(on: day)) != nil
    }

    public var firstDay: WorshipDay? {
        _ = file.revision
        let context = ModelContext(file.container)
        return [
            firstTaskDay(in: context), firstFocusDay(in: context), firstMarkedDay(in: context),
        ].compactMap(\.self).min().map(WorshipDay.init)
    }

    public func tasks(on day: CivilDay) -> [PlannedTask] {
        _ = file.revision
        return (try? readTasks(on: day)) ?? []
    }

    public func shownTasks(on day: CivilDay, at now: Date, in calendar: Calendar) -> [PlannedTask] {
        let tasks = tasks(on: day)
        guard day == CivilDay(of: now, in: calendar) else { return tasks }
        return earlierTasks(before: day).filter { $0.isRunning(at: now, in: calendar) } + tasks
    }

    public func tasksThatCanRun(on day: CivilDay) -> [PlannedTask] {
        earlierTasks(before: day) + tasks(on: day)
    }

    public func task(_ id: UUID) -> PlannedTask? {
        do {
            return try readTask(id)
        } catch {
            file.noteUnreadable()
            return nil
        }
    }

    public func isSaved(_ task: PlannedTask?, as id: UUID) -> Bool {
        guard canWrite else { return false }
        do {
            return try readTask(id) == task
        } catch {
            return false
        }
    }

    public func save(_ task: PlannedTask) {
        guard let task = TaskDraft(task).task(replacing: task) else { return }
        guard (try? readTasks(on: task.day)) != nil else {
            file.noteUnreadable()
            return
        }
        change(task.id, to: task)
    }

    public func setDone(_ isDone: Bool, _ id: UUID) {
        guard var task = self.task(id) else { return }
        task.isDone = isDone
        save(task)
    }

    public func delete(_ id: UUID) {
        guard task(id) != nil else { return }
        change(id, to: nil)
    }

    public func focusSeconds(on day: WorshipDay) -> Int {
        focusSeconds(on: day, without: nil)
    }

    func focusSeconds(on day: WorshipDay, without id: UUID?) -> Int {
        _ = file.revision
        let focus = (try? readFocus(on: day)) ?? [:]
        return focus.reduce(0) { $1.key == id ? $0 : $0 + $1.value }
    }

    var savedSession: SavedFocusSession? {
        do {
            return try readSession()
        } catch {
            file.noteUnreadable()
            return nil
        }
    }

    func save(_ stretch: FocusSession.Stretch?, _ saved: SavedFocusSession?, on day: WorshipDay) {
        if let stretch, stretch.seconds >= Self.leastFocusSeconds {
            focus[day]?[stretch.id] = stretch.seconds
            unsavedStretches[stretch.id] = (stretch, day)
        }
        unsavedSession = .some(saved)
        writeChanges()
    }

    func saveWaitingChanges() {
        guard !unsaved.isEmpty || !unsavedStretches.isEmpty || unsavedSession != nil
            || !unsavedHabits.isEmpty || !unsavedHabitDays.isEmpty else { return }
        writeChanges()
    }

    public func habits(on day: WorshipDay) -> [Habit] {
        _ = file.revision
        return habitEntries.filter { $0.isVisible(on: day) }.map(\.item)
    }

    func pastHabits(on day: WorshipDay, marked: Set<UUID>) -> [Habit] {
        habitEntries.filter {
            marked.contains($0.item.id) || ($0.addedOn <= day.id && $0.isVisible(on: day))
        }.map(\.item)
    }

    public func addHabit(name: String, color: HabitColor, on day: WorshipDay) {
        guard let name = name.trimmedOrNil else { return }
        let habit = Habit(id: UUID(), name: name, color: color)
        habitEntries.append(habit, on: day)
        saveHabits([habit.id])
    }

    public func saveHabit(_ habit: Habit) {
        guard let name = habit.name.trimmedOrNil, let index = habitEntries.index(of: habit.id) else { return }
        habitEntries[index].item = Habit(id: habit.id, name: name, color: habit.color)
        saveHabits([habit.id])
    }

    public func moveHabit(_ id: UUID, by places: Int, on day: WorshipDay) {
        guard let order = habitEntries.order(moving: id, by: places, on: day) else { return }
        habitEntries.arrange(in: order)
        saveHabits(order)
    }

    public func removeHabit(_ id: UUID, from day: WorshipDay) {
        guard let index = habitEntries.index(of: id) else { return }
        habitEntries[index].hide(from: day)
        saveHabits([id])
    }

    public func toggleHabit(_ id: UUID, on day: WorshipDay, today: WorshipDay) {
        guard today.adding(-Self.markableDaysBack) <= day, day <= today,
              let index = habitEntries.index(of: id), habitEntries[index].isVisible(on: day) else { return }
        guard var habits = try? readHabits(on: day) else {
            file.noteUnreadable()
            return
        }
        habits.toggle(id.uuidString)
        habitDays[day] = habits
        markedDays?[id, default: []].formSymmetricDifference([day])
        histories?.byHabit[id] = nil
        unsavedHabitDays.insert(day)
        writeChanges()
    }

    public func markedHabits(on day: WorshipDay) -> Set<UUID> {
        _ = file.revision
        return Set(((try? readHabits(on: day)) ?? []).compactMap(UUID.init))
    }

    public func history(of id: UUID, today: WorshipDay) -> HabitHistory? {
        _ = file.revision
        guard let index = habitEntries.index(of: id), let markedDays = try? readMarkedDays() else { return nil }
        if histories?.today != today {
            histories = (today, [:])
        }
        if let history = histories?.byHabit[id] { return history }
        let history = HabitHistory(
            marked: markedDays[id] ?? [], addedOn: WorshipDay(id: habitEntries[index].addedOn), today: today
        )
        histories?.byHabit[id] = history
        return history
    }

    private func firstTaskDay(in context: ModelContext) -> String? {
        let saved = try? context.first(by: SortDescriptor(\TaskRecord.day, comparator: .lexical)) {
            unsaved[$0.id] == nil
        }
        return (unsaved.values.map { $0?.day.id } + [saved?.day]).compactMap(\.self).min()
    }

    private func firstFocusDay(in context: ModelContext) -> String? {
        let saved = try? context.first(by: SortDescriptor(\FocusRecord.day, comparator: .lexical)) { $0.seconds > 0 }
        return (unsavedStretches.values.map(\.day.id) + [saved?.day]).compactMap(\.self).min()
    }

    private func firstMarkedDay(in context: ModelContext) -> String? {
        let known = Set(habitEntries.map(\.item.id.uuidString))
        let unsaved = unsavedHabitDays.filter { !known.isDisjoint(with: habitDays[$0] ?? []) }.min()
        let saved = try? context.first(by: SortDescriptor(\HabitDayRecord.day, comparator: .lexical)) {
            !unsavedHabitDays.contains(WorshipDay(id: $0.day)) && !known.isDisjoint(with: $0.habits)
        }
        return [unsaved?.id, saved?.day].compactMap(\.self).min()
    }

    private func earlierTasks(before day: CivilDay) -> [PlannedTask] {
        tasks(on: day.adding(-2)) + tasks(on: day.adding(-1))
    }

    private func canReadUnreadParts() -> Bool {
        let days = unreadDays
        let ids = unreadTasks
        let focusDays = unreadFocusDays
        let habitDays = unreadHabitDays
        let results = days.map { (try? readTasks(on: $0)) != nil }
            + ids.map(canReadTask)
            + focusDays.map { (try? readFocus(on: $0)) != nil }
            + [!isSessionUnread || canReadSession()]
            + habitDays.map { (try? readHabits(on: $0)) != nil }
            + [!areMarkedDaysUnread || (try? readMarkedDays()) != nil]
        return !results.contains(false)
    }

    private func canReadTask(_ id: UUID) -> Bool {
        do {
            _ = try readTask(id)
            return true
        } catch {
            return false
        }
    }

    private func readTask(_ id: UUID) throws -> PlannedTask? {
        if let change = unsaved[id] { return change }
        if let task = days.values.joined().first(where: { $0.id == id }) { return task }
        unreadTasks.insert(id)
        let task = try Self.record(of: id, in: ModelContext(file.container))?.task
        unreadTasks.remove(id)
        return task
    }

    private func readTasks(on day: CivilDay) throws -> [PlannedTask] {
        if let tasks = days[day] { return tasks }
        unreadDays.insert(day)
        let id = day.id
        let tasks = try ModelContext(file.container)
            .fetch(FetchDescriptor<TaskRecord>(predicate: #Predicate { $0.day == id }))
            .map(\.task)
            .filter { unsaved[$0.id] == nil }
            .inOrder
        days[day] = tasks
        unreadDays.remove(day)
        return tasks
    }

    private func change(_ id: UUID, to task: PlannedTask?) {
        for day in days.keys {
            days[day]?.removeAll { $0.id == id }
        }
        if let task, let tasks = days[task.day] {
            days[task.day] = (tasks + [task]).inOrder
        }
        unsaved.updateValue(task, forKey: id)
        writeChanges()
    }

    private func readFocus(on day: WorshipDay) throws -> [UUID: Int] {
        if let focus = focus[day] { return focus }
        unreadFocusDays.insert(day)
        let id = day.id
        var focus: [UUID: Int] = [:]
        for record in try ModelContext(file.container)
            .fetch(FetchDescriptor<FocusRecord>(predicate: #Predicate { $0.day == id })) {
            focus[record.id] = record.seconds
        }
        for (id, unsaved) in unsavedStretches where unsaved.day == day {
            focus[id] = unsaved.stretch.seconds
        }
        self.focus[day] = focus
        unreadFocusDays.remove(day)
        return focus
    }

    private func canReadSession() -> Bool {
        do {
            _ = try readSession()
            return true
        } catch {
            return false
        }
    }

    private func readSession() throws -> SavedFocusSession? {
        if let unsavedSession { return unsavedSession }
        isSessionUnread = true
        let data = try Self.sessionRecord(in: ModelContext(file.container))?.data
        isSessionUnread = false
        guard let data else { return nil }
        guard let saved = try? JSONDecoder().decode(SavedFocusSession.self, from: data) else {
            Self.log.error("The saved focus session cannot be read and is dropped")
            return nil
        }
        return saved
    }

    private func saveHabits(_ ids: [UUID]) {
        unsavedHabits.formUnion(ids)
        writeChanges()
    }

    private func readHabits(on day: WorshipDay) throws -> [String] {
        if let habits = habitDays[day] { return habits }
        if markedDays != nil { return [] }
        unreadHabitDays.insert(day)
        let habits = try Self.record(of: day, in: ModelContext(file.container))?.habits ?? []
        habitDays[day] = habits
        unreadHabitDays.remove(day)
        return habits
    }

    private func readMarkedDays() throws -> [UUID: Set<WorshipDay>] {
        if let markedDays { return markedDays }
        areMarkedDaysUnread = true
        for record in try ModelContext(file.container).fetch(FetchDescriptor<HabitDayRecord>()) {
            let day = WorshipDay(id: record.day)
            habitDays[day] = habitDays[day] ?? record.habits
        }
        var markedDays: [UUID: Set<WorshipDay>] = [:]
        for (day, habits) in habitDays {
            for id in habits.compactMap(UUID.init) {
                markedDays[id, default: []].insert(day)
            }
        }
        self.markedDays = markedDays
        areMarkedDaysUnread = false
        unreadHabitDays = []
        return markedDays
    }

    private func writeChanges() {
        file.save({ context in
            try writeTasks(in: context)
            try writeStretches(in: context)
            try writeSession(in: context)
            try context.write(unsavedHabits, of: habitEntries, as: HabitRecord.self)
            try writeHabitDays(in: context)
        }, onSaved: {
            unsaved = [:]
            unsavedStretches = [:]
            unsavedSession = nil
            unsavedHabits = []
            unsavedHabitDays = []
        })
    }

    private func writeTasks(in context: ModelContext) throws {
        for (id, task) in unsaved {
            let record = try Self.record(of: id, in: context)
            if let task, let record {
                record.task = task
            } else if let task {
                context.insert(TaskRecord(task))
            } else if let record {
                context.delete(record)
            }
        }
    }

    private func writeStretches(in context: ModelContext) throws {
        for (id, unsaved) in unsavedStretches {
            let descriptor = FetchDescriptor<FocusRecord>(predicate: #Predicate { $0.id == id })
            if let record = try context.fetch(descriptor).first {
                record.seconds = unsaved.stretch.seconds
            } else {
                context.insert(FocusRecord(unsaved.stretch, on: unsaved.day))
            }
        }
    }

    private func writeSession(in context: ModelContext) throws {
        guard let unsavedSession else { return }
        let record = try Self.sessionRecord(in: context)
        guard let saved = unsavedSession else {
            if let record { context.delete(record) }
            return
        }
        let data = try JSONEncoder().encode(saved)
        if let record {
            record.data = data
        } else {
            context.insert(FocusStateRecord(data))
        }
    }

    private func writeHabitDays(in context: ModelContext) throws {
        for day in unsavedHabitDays {
            guard let habits = habitDays[day] else { continue }
            if let record = try Self.record(of: day, in: context) {
                record.habits = habits
            } else {
                context.insert(HabitDayRecord(day: day.id, habits: habits))
            }
        }
    }

    private static func checkReading<Record: PersistentModel>(_: Record.Type, in context: ModelContext) throws {
        var first = FetchDescriptor<Record>()
        first.fetchLimit = 1
        _ = try context.fetch(first)
    }

    private static func sessionRecord(in context: ModelContext) throws -> FocusStateRecord? {
        try context.fetch(FetchDescriptor<FocusStateRecord>(predicate: #Predicate { $0.id == 0 })).first
    }

    private static func record(of day: WorshipDay, in context: ModelContext) throws -> HabitDayRecord? {
        let id = day.id
        return try context.fetch(FetchDescriptor<HabitDayRecord>(predicate: #Predicate { $0.day == id })).first
    }

    private static func record(of id: UUID, in context: ModelContext) throws -> TaskRecord? {
        try context.fetch(FetchDescriptor<TaskRecord>(predicate: #Predicate { $0.id == id })).first
    }
}

private extension [PlannedTask] {
    var inOrder: [PlannedTask] {
        sorted { ($0.startMinute, $0.name, $0.id.uuidString) < ($1.startMinute, $1.name, $1.id.uuidString) }
    }
}
