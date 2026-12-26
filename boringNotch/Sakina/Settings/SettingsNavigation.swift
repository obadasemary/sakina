import SwiftUI

@MainActor
final class SettingsNavigation: ObservableObject {
    static let shared = SettingsNavigation()

    @Published var selectedTab = "General"

    func showPrayerSettings() {
        show("Prayer")
    }

    func showWorshipSettings() {
        show("Worship")
    }

    func showDaySettings() {
        show("Today")
    }

    func showToolsSettings() {
        show("Tools")
    }

    private func show(_ tab: String) {
        selectedTab = tab
        SettingsWindowController.shared.showWindow()
    }
}
