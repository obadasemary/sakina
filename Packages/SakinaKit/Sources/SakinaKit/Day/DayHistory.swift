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

    public var isEmpty: Bool {
        prayers.isEmpty && sunnah.isEmpty && extras.isEmpty && quranPages == 0 && tasbeeh == 0
            && tasks.isEmpty && focusSeconds == 0 && doneHabits.isEmpty
    }

    @MainActor public init(_ day: WorshipDay, worship: WorshipStore, planner: PlannerStore) {
        let summary = worship.summary(of: day)
        let habits = planner.pastHabits(on: day)
        self.day = day
        prayers = SakinaPrayer.allCases.filter(summary.prayers.contains)
        sunnah = SunnahPrayer.allCases.filter(summary.sunnah.contains)
        extras = Self.extras(summary.extras, on: day, in: worship)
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

    @MainActor private static func extras(
        _ marked: Set<UUID>, on day: WorshipDay, in worship: WorshipStore
    ) -> [ExtraWorship] {
        let listed = worship.extras(on: day).filter { marked.contains($0.id) }
        let removed = marked.subtracting(listed.map(\.id)).compactMap(worship.extra)
        return listed + removed.sorted { ($0.name, $0.id.uuidString) < ($1.name, $1.id.uuidString) }
    }
}
