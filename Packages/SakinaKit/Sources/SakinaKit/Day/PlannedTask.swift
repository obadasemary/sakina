import Foundation

public struct PlannedTask: Identifiable, Equatable, Sendable {
    static let minutesInDay = 1440

    public let id: UUID
    public var name: String
    public var day: CivilDay
    public var startMinute: Int
    public var minutes: Int
    public var isDone: Bool

    public func interval(in calendar: Calendar) -> DateInterval {
        DateInterval(start: day.date(atMinute: startMinute, in: calendar), duration: TimeInterval(max(0, minutes) * 60))
    }

    public func isRunning(at now: Date, in calendar: Calendar) -> Bool {
        let interval = interval(in: calendar)
        return !isDone && interval.start <= now && now < interval.end
    }
}
