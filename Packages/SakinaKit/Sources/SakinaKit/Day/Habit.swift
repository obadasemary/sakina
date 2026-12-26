import Foundation

public enum HabitColor: String, CaseIterable, Codable, Sendable {
    case blue, orange, green, purple, teal, yellow, pink, indigo

    public static func next(after habits: [Habit]) -> HabitColor {
        let uses = Dictionary(grouping: habits, by: \.color).mapValues(\.count)
        return allCases.min { uses[$0, default: 0] < uses[$1, default: 0] } ?? .blue
    }
}

public struct Habit: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var color: HabitColor
}

public struct HabitHistory: Equatable, Sendable {
    public enum Cell: Equatable, Sendable {
        case done, notDone, beforeAdded
    }

    public let currentStreak: Int
    public let longestStreak: Int

    private let marked: Set<WorshipDay>
    private let addedOn: WorshipDay
    private let today: WorshipDay

    public init(marked: Set<WorshipDay>, addedOn: WorshipDay, today: WorshipDay) {
        var run = 0
        var longest = 0
        var last: WorshipDay?
        for day in marked.filter({ $0 <= today }).sorted() {
            let goesOn = last.map { Self.isUnbroken(from: $0, to: day, addedOn: addedOn) } ?? false
            run = goesOn ? run + 1 : 1
            longest = max(longest, run)
            last = day
        }
        let isCurrent = last.map { $0 == today || Self.isUnbroken(from: $0, to: today, addedOn: addedOn) } ?? false
        currentStreak = isCurrent ? run : 0
        longestStreak = longest
        self.marked = marked
        self.addedOn = addedOn
        self.today = today
    }

    public func cell(on day: WorshipDay) -> Cell {
        if day <= today, marked.contains(day) { return .done }
        return day < addedOn ? .beforeAdded : .notDone
    }

    public func doneCount(inLast days: Int) -> Int {
        guard days > 0 else { return 0 }
        let first = today.adding(1 - days)
        return marked.count { first <= $0 && $0 <= today }
    }

    private static func isUnbroken(from earlier: WorshipDay, to later: WorshipDay, addedOn: WorshipDay) -> Bool {
        later <= addedOn || earlier.adding(1) == later
    }
}
