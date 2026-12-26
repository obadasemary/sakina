import AppKit
import Defaults

struct LockScreenDisplay: Equatable {
    let frame: CGRect
    let notchSize: CGSize
    let hasNotch: Bool

    @MainActor static var current: [LockScreenDisplay] {
        screens.compactMap { screen in
            let size = getClosedNotchSize(screenUUID: screen.displayUUID)
            guard size.height > 0 else { return nil }
            return LockScreenDisplay(frame: screen.frame, notchSize: size, hasNotch: screen.safeAreaInsets.top > 0)
        }
    }

    @MainActor private static var screens: [NSScreen] {
        guard !Defaults[.showOnAllDisplays] else { return NSScreen.screens }
        let coordinator = BoringViewCoordinator.shared
        if let preferred = coordinator.preferredScreenUUID.flatMap({ NSScreen.screen(withUUID: $0) }) {
            return [preferred]
        }
        guard Defaults[.automaticallySwitchDisplay] else { return [] }
        let screen = NSScreen.screen(withUUID: coordinator.selectedScreenUUID) ?? NSScreen.screens.first
        return screen.map { [$0] } ?? []
    }
}
