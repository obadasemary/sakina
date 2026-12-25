import Foundation

public struct TaskAlert: Identifiable, Equatable, Sendable {
    public struct ID: Hashable, Sendable {
        public let taskID: UUID
        public let day: CivilDay
        public let startMinute: Int
    }

    public let task: PlannedTask
    public let start: Date, end: Date

    init(_ task: PlannedTask, in calendar: Calendar) {
        let interval = task.interval(in: calendar)
        self.task = task
        start = interval.start
        end = interval.end
    }

    public var id: ID {
        ID(taskID: task.id, day: task.day, startMinute: task.startMinute)
    }
}

public struct TaskAlertPlanner: Sendable {
    private static let rememberedDays = 30

    public private(set) var current: TaskAlert?
    private var waiting: [TaskAlert] = []
    private var expected: [UUID: TaskAlert.ID] = [:]
    private var announced: Set<TaskAlert.ID> = []
    private var checkedDay: CivilDay?

    public init() {}

    public mutating func update(_ tasks: [PlannedTask], isOn: Bool, at now: Date, in calendar: Calendar) {
        guard isOn else {
            current = nil
            waiting = []
            expected = [:]
            checkedDay = nil
            return
        }
        let alerts = tasks.map { TaskAlert($0, in: calendar) }
        noteStarts(of: alerts, at: now)
        let today = CivilDay(of: now, in: calendar)
        forgetStarts(before: today.adding(-Self.rememberedDays))
        checkedDay = today
        withdrawCurrent(ifAheadIn: alerts, at: now)

        let open = alerts.filter { !$0.task.isDone && now < $0.end }
        current = open.first { $0.id == current?.id }
        waiting = open.filter { expected[$0.task.id] == $0.id && !announced.contains($0.id) }.sorted {
            ($0.start, $0.task.name, $0.task.id.uuidString) < ($1.start, $1.task.name, $1.task.id.uuidString)
        }
        if current == nil {
            announceNext(at: now)
        }
    }

    public mutating func finishCurrent(at now: Date) {
        current = nil
        announceNext(at: now)
    }

    public mutating func noteEdit(of id: UUID, to task: PlannedTask?) {
        guard let start = expected[id], start.day != task?.day || start.startMinute != task?.startMinute else { return }
        expected[id] = nil
    }

    public func nextWake(after now: Date, in calendar: Calendar) -> Date {
        let alerts = waiting.map { TaskAlert($0.task, in: calendar) }
        if current == nil && alerts.contains(where: { $0.start <= now && now < $0.end }) { return now }
        let midnight = CivilDay(of: now, in: calendar).adding(1).start(in: calendar)
        return alerts.map(\.start).filter { now < $0 && $0 < midnight }.min() ?? midnight
    }

    private mutating func noteStarts(of alerts: [TaskAlert], at now: Date) {
        for alert in alerts {
            let isOnNewDay = checkedDay.map { $0 < alert.task.day } ?? false
            let isExpected = now < alert.start || isOnNewDay || expected[alert.task.id] == alert.id
            expected[alert.task.id] = isExpected && !alert.task.isDone ? alert.id : nil
        }
    }

    private mutating func forgetStarts(before day: CivilDay) {
        expected = expected.filter { $0.value.day >= day }
        announced = announced.filter { $0.day >= day }
    }

    private mutating func withdrawCurrent(ifAheadIn alerts: [TaskAlert], at now: Date) {
        guard let current, alerts.contains(where: { $0.id == current.id && now < $0.start }) else { return }
        announced.remove(current.id)
        self.current = nil
    }

    private mutating func announceNext(at now: Date) {
        waiting.removeAll { $0.end <= now }
        guard let index = waiting.firstIndex(where: { $0.start <= now }) else { return }
        let next = waiting.remove(at: index)
        announced.insert(next.id)
        current = next
    }
}
