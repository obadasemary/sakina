import Foundation
import SwiftData

@MainActor @Observable
public final class PlannerStore {
    private typealias TaskRecord = PlannerSchema.TaskRecord

    private let file: StoreFile
    @ObservationIgnored private var days: [CivilDay: [PlannedTask]] = [:]
    @ObservationIgnored private var unreadDays: Set<CivilDay> = []
    @ObservationIgnored private var unreadTasks: Set<UUID> = []
    @ObservationIgnored private var unsaved: [UUID: PlannedTask?] = [:]

    public init(url: URL) {
        file = StoreFile(PlannerSchema.self, url: url) { context in
            var first = FetchDescriptor<TaskRecord>()
            first.fetchLimit = 1
            _ = try context.fetch(first)
        }
    }

    public var isSaving: Bool {
        _ = file.revision
        let days = unreadDays
        let ids = unreadTasks
        return file.isSaving
            && days.allSatisfy { (try? readTasks(on: $0)) != nil }
            && ids.allSatisfy(canReadTask)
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

    private func earlierTasks(before day: CivilDay) -> [PlannedTask] {
        tasks(on: day.adding(-2)) + tasks(on: day.adding(-1))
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
        file.save({ context in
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
        }, onSaved: {
            unsaved = [:]
        })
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
