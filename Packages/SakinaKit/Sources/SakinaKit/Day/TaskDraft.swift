import Foundation

public struct TaskDraft: Equatable, Sendable {
    public var name: String
    public var day: CivilDay
    public var startMinute: Int
    public var minutes: Int

    public init(on day: CivilDay, at now: Date, in calendar: Calendar) {
        let time = calendar.gregorian.dateComponents([.hour, .minute], from: now)
        let minute = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        let nextHalfHour = (minute + 29) / 30 * 30
        let isPastMidnight = nextHalfHour == PlannedTask.minutesInDay
        name = ""
        self.day = isPastMidnight && day == CivilDay(of: now, in: calendar) ? day.adding(1) : day
        startMinute = isPastMidnight ? 0 : nextHalfHour
        minutes = 60
    }

    public init(_ task: PlannedTask) {
        name = task.name
        day = task.day
        startMinute = task.startMinute
        minutes = task.minutes
    }

    public var endMinute: Int {
        get { (startMinute + minutes) % PlannedTask.minutesInDay }
        set {
            let length = (newValue - startMinute) % PlannedTask.minutesInDay
            minutes = length < 0 ? length + PlannedTask.minutesInDay : length
        }
    }

    public var isValid: Bool {
        name.trimmedOrNil != nil
            && (0..<PlannedTask.minutesInDay).contains(startMinute)
            && (1..<PlannedTask.minutesInDay).contains(minutes)
    }

    public func task(replacing old: PlannedTask?) -> PlannedTask? {
        guard isValid, let name = name.trimmedOrNil else { return nil }
        return PlannedTask(
            id: old?.id ?? UUID(), name: name, day: day,
            startMinute: startMinute, minutes: minutes, isDone: old?.isDone ?? false
        )
    }
}
