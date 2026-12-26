import Defaults
import SakinaKit

enum FocusMode: String, CaseIterable, Defaults.Serializable {
    case pomodoro, timer, stopwatch

    var title: String {
        switch self {
        case .pomodoro: String(localized: "Pomodoro")
        case .timer: String(localized: "Timer")
        case .stopwatch: String(localized: "Stopwatch")
        }
    }
}

extension FocusSession.Mode {
    var focusMode: FocusMode {
        switch self {
        case .pomodoro: .pomodoro
        case .timer: .timer
        case .stopwatch: .stopwatch
        }
    }
}
