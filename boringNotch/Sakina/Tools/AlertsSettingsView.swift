import Defaults
import SwiftUI

struct AlertsSettingsView: View {
    @Default(.taskAlert) private var showsTaskAlert
    @Default(.alertLinkCleaned) private var showsCleanedLinks
    @Default(.alertKeepAwakeEnded) private var showsKeepAwakeEnded

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    PageLink(title: "Prayer", open: SettingsNavigation.shared.showPrayerSettings)
                } label: {
                    Text("Adhan")
                    Text("Each prayer has its own setting.")
                }
                LabeledContent("Dhikr reminder") {
                    PageLink(title: "Worship", open: SettingsNavigation.shared.showWorshipSettings)
                }
                Toggle("Task start alert", isOn: $showsTaskAlert)
                Toggle("Cleaned links", isOn: $showsCleanedLinks)
                Toggle("Keep awake ended", isOn: $showsKeepAwakeEnded)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Alerts")
    }
}

private struct PageLink: View {
    let title: LocalizedStringKey
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "chevron.forward")
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
        }
    }
}
