import Foundation

public struct DayHistory: Equatable, Sendable {
    public enum Part: CaseIterable, Sendable {
        case worship, tasks, focus, habits
    }

    public let day: WorshipDay
    public let prayers: [SakinaPrayer]
    public let sunnah: [SunnahPrayer]
    public let extras: [ExtraWorship]
    public let quranPages: Int
    public let tasbeeh: Int
    public let tasks: [PlannedTask]
    public let focusSeconds: Int
    public let habits: [Habit]
    public let doneHabits: Set<UUID>
    public let unreadParts: Set<Part>
    private let hasWorship: Bool

    public var isEmpty: Bool {
        unreadParts.isEmpty && !hasWorship && tasks.isEmpty && focusSeconds == 0 && doneHabits.isEmpty
    }

    @MainActor public init(_ day: WorshipDay, worship: WorshipStore, planner: PlannerStore) {
        var summary = worship.summary(of: day)
        extras = worship.extras(marked: summary.extras)
        summary.extras = Set(extras.map(\.id))
        hasWorship = !summary.isEmpty
        let marked = planner.markedHabits(on: day)
        let habits = planner.pastHabits(on: day, marked: marked)
        self.day = day
        prayers = SakinaPrayer.allCases.filter(summary.prayers.contains)
        sunnah = SunnahPrayer.allCases.filter(summary.sunnah.contains)
        quranPages = summary.quranPages
        tasbeeh = summary.tasbeeh.total
        tasks = planner.tasks(on: CivilDay(id: day.id))
        focusSeconds = planner.focusSeconds(on: day)
        self.habits = habits
        doneHabits = marked.intersection(habits.map(\.id))
        unreadParts = Self.unreadParts(on: day, worship: worship, planner: planner)
    }

    @MainActor public static func unreadParts(
        on day: WorshipDay, worship: WorshipStore, planner: PlannerStore
    ) -> Set<Part> {
        Set(Part.allCases.filter { part in
            switch part {
            case .worship: !worship.hasRead(day)
            case .tasks: !planner.hasReadTasks(on: CivilDay(id: day.id))
            case .focus: !planner.hasReadFocus(on: day)
            case .habits: !planner.hasReadHabits(on: day)
            }
        })
    }

    @MainActor public static func firstDay(
        worship: WorshipStore, planner: PlannerStore, today: WorshipDay
    ) -> WorshipDay {
        [worship.firstDay, planner.firstDay].compactMap(\.self).reduce(today, min)
    }
}
