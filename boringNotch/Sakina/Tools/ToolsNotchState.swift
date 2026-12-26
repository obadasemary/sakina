import Defaults
import Observation

@MainActor
@Observable
final class ToolsNotchState {
    private(set) var showsClipboard = false
    @ObservationIgnored private var isWatchingLock = false

    func showClipboard() {
        showsClipboard = Defaults[.toolsPage] == .clipboard && !ScreenLock.shared.isLocked
    }

    func coverClipboard() {
        showsClipboard = false
    }

    func watchLock() {
        guard !isWatchingLock else { return }
        isWatchingLock = true
        ScreenLock.shared.onChange { [weak self] isLocked in
            if isLocked {
                self?.coverClipboard()
            }
        }
    }
}
