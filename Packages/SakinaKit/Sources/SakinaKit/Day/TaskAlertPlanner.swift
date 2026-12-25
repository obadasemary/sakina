import Foundation

public struct TaskAlert: Equatable, Sendable {
    public let task: PlannedTask
    public let start: Date, end: Date

    init(_ task: PlannedTask, in calendar: Calendar) {
        let interval = task.interval(in: calendar)
        self.task = task
        start = interval.start
        end = interval.end
    }
}

public struct TaskAlertPlanner: Sendable {
    private struct PlannedStart: Hashable {
        let id: UUID
        let day: CivilDay
        let minute: Int

        init(_ alert: TaskAlert) {
            id = alert.task.id
            day = alert.task.day
            minute = alert.task.startMinute
        }
    }

    public private(set) var current: TaskAlert?
    private var waiting: [TaskAlert] = []
    private var announced: Set<PlannedStart> = []
    private var checkedDay: CivilDay?

    public init() {}

    public mutating func update(_ tasks: [PlannedTask], isOn: Bool, at now: Date, in calendar: Calendar) {
        guard isOn else {
            current = nil
            waiting = []
            checkedDay = nil
            return
        }
        let alerts = tasks.filter { !$0.isDone }.map { TaskAlert($0, in: calendar) }.filter { now < $0.end }
        let currentStart = current.map(PlannedStart.init)
        let awaited = Set(waiting.map(PlannedStart.init))
        current = alerts.first { PlannedStart($0) == currentStart }
        waiting = alerts.filter { alert in
            let start = PlannedStart(alert)
            guard !announced.contains(start) else { return false }
            let isOnNewDay = checkedDay.map { $0 < start.day } ?? false
            return now < alert.start || awaited.contains(start) || isOnNewDay
        }.sorted {
            ($0.start, $0.task.name, $0.task.id.uuidString) < ($1.start, $1.task.name, $1.task.id.uuidString)
        }
        checkedDay = CivilDay(of: now, in: calendar)
        if current == nil {
            announceNext(at: now)
        }
    }

    public mutating func finishCurrent(at now: Date) {
        current = nil
        announceNext(at: now)
    }

    public func nextWake(after now: Date, in calendar: Calendar) -> Date {
        let midnight = CivilDay(of: now, in: calendar).adding(1).start(in: calendar)
        let starts = waiting.map { $0.task.interval(in: calendar).start }
        return starts.filter { now < $0 && $0 < midnight }.min() ?? midnight
    }

    private mutating func announceNext(at now: Date) {
        waiting.removeAll { $0.end <= now }
        guard let index = waiting.firstIndex(where: { $0.start <= now }) else { return }
        let next = waiting.remove(at: index)
        announced.insert(PlannedStart(next))
        current = next
    }
}
