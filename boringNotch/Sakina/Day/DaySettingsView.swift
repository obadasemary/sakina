import Defaults
import KeyboardShortcuts
import SakinaKit
import SwiftUI

struct DaySettingsView: View {
    @Default(.taskAlert) private var showsAlert
    @Default(.taskAlertSound) private var playsSound

    private let services: PlannerServices

    init(services: PlannerServices? = nil) {
        self.services = services ?? .shared
    }

    var body: some View {
        Form {
            Section {
                Toggle("Task start alert", isOn: $showsAlert)
                Toggle("Sound with the task alert", isOn: $playsSound)
                    .disabled(!showsAlert)
            }
            FocusSettingsSection(text: services.timeText)
            Section {
                KeyboardShortcuts.Recorder("New task shortcut", name: .newTask)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Today")
    }
}

private struct FocusSettingsSection: View {
    @Default(.focusLengths) private var lengths
    @Default(.focusSound) private var playsSound
    @Default(.focusGoalMinutes) private var goalMinutes
    @State private var focus: NumberEntry
    @State private var shortBreak: NumberEntry
    @State private var longBreak: NumberEntry

    private let text: PrayerTimeText

    init(text: PrayerTimeText) {
        self.text = text
        let lengths = Defaults[.focusLengths]
        _focus = State(initialValue: NumberEntry(lengths.focus, in: 5...180, format: text))
        _shortBreak = State(initialValue: NumberEntry(lengths.shortBreak, in: 1...30, format: text))
        _longBreak = State(initialValue: NumberEntry(lengths.longBreak, in: 5...60, format: text))
    }

    var body: some View {
        Section {
            LabeledContent("Focus and break") {
                HStack(spacing: 6) {
                    NumberField(title: "Focus", entry: $focus) { lengths.focus = $0 }
                    Text(String(localized: "focusLengths.and", defaultValue: "and"))
                    NumberField(title: "Break", entry: $shortBreak) { lengths.shortBreak = $0 }
                    Text(String(localized: "focusLengths.minutes", defaultValue: "min"))
                }
            }
            LabeledContent("Long break after \(text.number(FocusSession.rounds)) sessions") {
                HStack(spacing: 6) {
                    NumberField(title: "Long break", entry: $longBreak) { lengths.longBreak = $0 }
                    Text(String(localized: "focusLengths.minutes", defaultValue: "min"))
                }
            }
            Toggle("Sound when time is up", isOn: $playsSound)
            LabeledContent("Daily focus goal") {
                HStack(spacing: 10) {
                    Text(text.length(minutes: goalMinutes))
                    Stepper("Daily focus goal", value: $goalMinutes, in: 30...720, step: 30)
                        .labelsHidden()
                        .accessibilityValue(text.length(minutes: goalMinutes))
                }
            }
        }
        .onChange(of: lengths) {
            focus.show(lengths.focus)
            shortBreak.show(lengths.shortBreak)
            longBreak.show(lengths.longBreak)
        }
    }
}
