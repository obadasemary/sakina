import Defaults
import SwiftUI

struct AlertsSettingsView: View {
    @Default(.taskAlert) private var showsTaskAlert
    @Default(.alertCharger) private var showsCharger
    @Default(.alertLowBattery) private var showsLowBattery
    @Default(.alertFullyCharged) private var showsFullyCharged
    @Default(.alertAirDropSent) private var showsAirDropSent
    @Default(.alertLinkCleaned) private var showsCleanedLinks
    @Default(.alertKeepAwakeEnded) private var showsKeepAwakeEnded
    @Default(.alertHeadphones) private var showsHeadphones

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
                Toggle(isOn: $showsCharger) {
                    Text("Charger")
                    Text("Connected or disconnected, and Low Power Mode.")
                }
                Toggle(isOn: $showsLowBattery) {
                    Text("Low battery")
                    Text("At 20% and 10%.")
                }
                Toggle("Fully charged", isOn: $showsFullyCharged)
                Toggle(isOn: $showsHeadphones) {
                    Text("Headphones")
                    Text("When headphones connect.")
                }
                Toggle(isOn: $showsAirDropSent) {
                    Text(verbatim: "AirDrop")
                    Text("When a file from the shelf finishes sending.")
                }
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
