import SwiftUI

@MainActor
final class SettingsNavigation: ObservableObject {
    static let shared = SettingsNavigation()

    @Published var selectedTab = "General"
    @Published private(set) var scrollTarget: ScrollTarget?

    enum ScrollTarget {
        case shortcuts
    }

    func showPrayerSettings() {
        show("Prayer")
    }

    func showWorshipSettings() {
        show("Worship")
    }

    func showDaySettings() {
        show("Today")
    }

    func showToolsSettings(at target: ScrollTarget? = nil) {
        scrollTarget = target
        show("Tools")
    }

    func clearScrollTarget() {
        scrollTarget = nil
    }

    private func show(_ tab: String) {
        selectedTab = tab
        SettingsWindowController.shared.showWindow()
    }
}
