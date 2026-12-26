import Defaults
import SakinaKit
import SwiftUI

struct LockScreenSettingsView: View {
    @Default(.lockScreenGate) private var gate
    @Default(.lockScreenMedia) private var showsMedia
    @Default(.lockScreenTimer) private var showsTimer
    @Default(.lockScreenHeadphones) private var showsHeadphones
    @Default(.lockScreenCharging) private var showsCharging
    @Default(.lockScreenAdhan) private var showsAdhan
    @Default(.lockScreenCover) private var showsCover

    private let controller: LockScreenController

    init(controller: LockScreenController? = nil) {
        self.controller = controller ?? .shared
    }

    var body: some View {
        let status = gate?.status(isAvailable: controller.isAvailable) ?? controller.status
        Form {
            Section {
                Toggle(isOn: Binding(get: { status == .on }, set: { controller.turn(on: $0) })) {
                    Text("Show on lock screen")
                    if let note = note(for: status) {
                        Text(note)
                    }
                }
                .disabled(status == .unavailable)
            }
            Section {
                Toggle("Songs and radio", isOn: $showsMedia)
                Toggle("Show album cover", isOn: $showsCover)
                    .disabled(!showsMedia)
                Toggle("Timer", isOn: $showsTimer)
                Toggle("Headphones", isOn: $showsHeadphones)
                Toggle(isOn: $showsCharging) {
                    Text(String(localized: "lockScreen.chargingSwitch", defaultValue: "Charging"))
                }
                Toggle("Adhan", isOn: $showsAdhan)
            } footer: {
                Text("Titles, names, tasks and other private details never show on the lock screen.")
                Text("Headphones and charging also need their switch in Alerts. Songs and radio need “Show music live activity” in Media.")
            }
            .disabled(status != .on)
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Lock screen")
    }

    private func note(for status: LockScreenGate.Status) -> LocalizedStringKey? {
        switch status {
        case .on, .off: nil
        case .unavailable: "Not available on this version of macOS."
        case .offAfterCrash: "Turned off because Sakina quit while locking. You can turn it on again."
        case .offAfterUpdate: "Turned off after updating to a new macOS. Turn it on to try it."
        }
    }
}
