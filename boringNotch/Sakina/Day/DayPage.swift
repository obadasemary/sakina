import Defaults
import Foundation

enum DayPage: String, RailPage, Defaults.Serializable {
    case tasks, focus, habits

    var title: String {
        switch self {
        case .tasks: String(localized: "Tasks")
        case .focus: String(localized: "Focus")
        case .habits: String(localized: "Habits")
        }
    }

    var icon: String {
        switch self {
        case .tasks: "checklist"
        case .focus: "timer"
        case .habits: "flame.fill"
        }
    }
}
