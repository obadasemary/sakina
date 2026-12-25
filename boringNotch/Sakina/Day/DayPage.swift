import Defaults
import Foundation

enum DayPage: String, RailPage, Defaults.Serializable {
    case tasks

    var title: String {
        switch self {
        case .tasks: String(localized: "Tasks")
        }
    }

    var icon: String {
        switch self {
        case .tasks: "checklist"
        }
    }
}
