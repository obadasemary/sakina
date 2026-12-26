import Observation
import SakinaKit

@MainActor
@Observable
final class DayNotchState {
    private(set) var chosenDay: CivilDay?
    var chosenHabit: Habit.ID?

    func show(_ day: CivilDay, today: CivilDay) {
        chosenDay = day == today ? nil : day
    }

    func returnToToday() {
        chosenDay = nil
    }
}
