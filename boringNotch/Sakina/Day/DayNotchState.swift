import Observation
import SakinaKit

@MainActor
@Observable
final class DayNotchState {
    private(set) var chosenDay: CivilDay?
    private(set) var pastDay: WorshipDay?
    var chosenHabit: Habit.ID?

    func show(_ day: CivilDay, today: CivilDay) {
        chosenDay = day == today ? nil : day
    }

    func showPast(_ day: WorshipDay, today: WorshipDay) {
        pastDay = day < today ? day : nil
    }

    func leaveHistory() {
        pastDay = nil
    }

    func returnToToday() {
        chosenDay = nil
        leaveHistory()
    }
}
