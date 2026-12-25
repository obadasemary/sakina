import Defaults
import KeyboardShortcuts
import SwiftUI

struct DaySettingsView: View {
    @Default(.taskAlert) private var showsAlert
    @Default(.taskAlertSound) private var playsSound

    var body: some View {
        Form {
            Section {
                Toggle("Task start alert", isOn: $showsAlert)
                Toggle("Sound with the task alert", isOn: $playsSound)
                    .disabled(!showsAlert)
            }
            Section {
                KeyboardShortcuts.Recorder("New task shortcut", name: .newTask)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Today")
    }
}
