import Foundation

public enum TaskCard: Equatable, Sendable {
    case running(PlannedTask, remaining: TimeInterval, progress: Double)
    case next(PlannedTask, start: Date)
    case nothingLeft
}

extension TaskCard {
    public init(_ tasks: [PlannedTask], at now: Date, in calendar: Calendar) {
        let today = CivilDay(of: now, in: calendar)
        let open = tasks.filter { !$0.isDone }.map { (task: $0, interval: $0.interval(in: calendar)) }
        let running = open.filter { $0.task.isRunning(at: now, in: calendar) }.min { $0.interval.end < $1.interval.end }
        let next = open.filter { $0.task.day == today && now < $0.interval.start }
            .min { $0.interval.start < $1.interval.start }
        if let (task, interval) = running {
            self = .running(
                task, remaining: interval.end.timeIntervalSince(now),
                progress: now.timeIntervalSince(interval.start) / interval.duration
            )
        } else if let next {
            self = .next(next.task, start: next.interval.start)
        } else {
            self = .nothingLeft
        }
    }
}
