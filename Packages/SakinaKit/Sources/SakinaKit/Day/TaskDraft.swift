import Foundation

public struct TaskDraft: Equatable, Sendable {
    public var name: String
    public var day: CivilDay
    public var startMinute: Int
    public var minutes: Int

    public init(on day: CivilDay, at now: Date, in calendar: Calendar) {
        let nextHalfHour = (now.minuteOfDay(in: calendar) + 29) / 30 * 30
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

    public func endMinute(in calendar: Calendar) -> Int {
        start(in: calendar).addingTimeInterval(TimeInterval(minutes * 60)).minuteOfDay(in: calendar)
    }

    public mutating func setEndMinute(_ minute: Int, in calendar: Calendar) {
        guard minute != endMinute(in: calendar) else { return }
        let start = start(in: calendar)
        let end = day.date(atMinute: minute, in: calendar)
        guard end != start else {
            minutes = 0
            return
        }
        let next = [end, end.repeated(on: day, in: calendar), day.adding(1).date(atMinute: minute, in: calendar)]
            .compactMap(\.self)
            .first { start < $0 }
        let length = (next ?? start).timeIntervalSince(start) / 60
        minutes = min(Int(length), PlannedTask.minutesInDay - 1)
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

    private func start(in calendar: Calendar) -> Date {
        day.date(atMinute: startMinute, in: calendar)
    }
}

private extension Date {
    func minuteOfDay(in calendar: Calendar) -> Int {
        let time = calendar.gregorian.dateComponents([.hour, .minute], from: self)
        return (time.hour ?? 0) * 60 + (time.minute ?? 0)
    }

    func repeated(on day: CivilDay, in calendar: Calendar) -> Date? {
        let zone = calendar.timeZone
        let clockGoesBack = zone.secondsFromGMT(for: self) - zone.secondsFromGMT(for: day.adding(1).start(in: calendar))
        let later = addingTimeInterval(TimeInterval(clockGoesBack))
        return clockGoesBack > 0 && later.minuteOfDay(in: calendar) == minuteOfDay(in: calendar) ? later : nil
    }
}
