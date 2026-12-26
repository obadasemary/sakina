import Foundation

public struct DayHistory: Equatable, Sendable {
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
    private let hasWorship: Bool

    public var isEmpty: Bool {
        !hasWorship && tasks.isEmpty && focusSeconds == 0 && doneHabits.isEmpty
    }

    @MainActor public init(_ day: WorshipDay, worship: WorshipStore, planner: PlannerStore) {
        var summary = worship.summary(of: day)
        extras = worship.markedExtras(on: day)
        summary.extras = Set(extras.map(\.id))
        hasWorship = !summary.isEmpty
        let habits = planner.pastHabits(on: day)
        self.day = day
        prayers = SakinaPrayer.allCases.filter(summary.prayers.contains)
        sunnah = SunnahPrayer.allCases.filter(summary.sunnah.contains)
        quranPages = summary.quranPages
        tasbeeh = summary.tasbeeh.total
        tasks = planner.tasks(on: CivilDay(id: day.id))
        focusSeconds = planner.focusSeconds(on: day)
        self.habits = habits
        doneHabits = planner.markedHabits(on: day).intersection(habits.map(\.id))
    }

    @MainActor public static func firstDay(
        worship: WorshipStore, planner: PlannerStore, today: WorshipDay
    ) -> WorshipDay {
        [worship.firstDay, planner.firstDay].compactMap(\.self).reduce(today, min)
    }
}
