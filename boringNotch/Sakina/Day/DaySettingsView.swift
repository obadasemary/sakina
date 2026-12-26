import Defaults
import KeyboardShortcuts
import SakinaKit
import SwiftUI

struct DaySettingsView: View {
    @Default(.taskAlert) private var showsAlert
    @Default(.taskAlertSound) private var playsSound
    @State private var editor: HabitEdit?
    @State private var habitToRemove: Habit?
    @State private var isConfirmingRemoval = false

    private let services: PlannerServices

    private var worship: WorshipServices { .shared }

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
            HabitSettingsSection(
                habits: services.store.habits(on: worship.today), isSaving: services.store.isSaving,
                text: services.timeText, edit: { editor = $0 }, move: move, remove: confirmRemoval
            )
            Section {
                KeyboardShortcuts.Recorder("New task shortcut", name: .newTask)
            }
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Today")
        .sheet(item: $editor) { editor in
            switch editor {
            case .new:
                HabitEditor(
                    title: "New habit", name: "", color: .next(after: services.store.habits(on: worship.today)), save: add
                )
            case .habit(let habit):
                HabitEditor(title: "Edit habit", name: habit.name, color: habit.color) {
                    var habit = habit
                    habit.name = $0
                    habit.color = $1
                    services.store.saveHabit(habit)
                }
            }
        }
        .alert(
            Text("Remove “\(habitToRemove?.name ?? "")”?"), isPresented: $isConfirmingRemoval, presenting: habitToRemove
        ) { habit in
            Button("Remove", role: .destructive) {
                remove(habit.id)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Past days keep it.")
        }
    }

    private func add(name: String, color: HabitColor) {
        worship.refresh()
        services.store.addHabit(name: name, color: color, on: worship.today)
    }

    private func move(_ id: Habit.ID, by places: Int) {
        worship.refresh()
        services.store.moveHabit(id, by: places, on: worship.today)
    }

    private func confirmRemoval(of habit: Habit) {
        habitToRemove = habit
        isConfirmingRemoval = true
    }

    private func remove(_ id: Habit.ID) {
        worship.refresh()
        services.store.removeHabit(id, from: worship.today)
    }
}

private enum HabitEdit: Identifiable {
    case new
    case habit(Habit)

    var id: UUID? {
        switch self {
        case .new: nil
        case .habit(let habit): habit.id
        }
    }
}

private struct HabitSettingsSection: View {
    let habits: [Habit]
    let isSaving: Bool
    let text: PrayerTimeText
    let edit: (HabitEdit) -> Void
    let move: (Habit.ID, Int) -> Void
    let remove: (Habit) -> Void

    var body: some View {
        Section {
            LabeledContent("Habits") {
                HStack(spacing: 12) {
                    if !habits.isEmpty {
                        Text(String(
                            localized: "\(text.number(habits.count)) habits (\(habits.count))", locale: text.locale
                        ))
                    }
                    RowButton(title: "Add a habit", icon: "plus") { edit(.new) }
                }
            }
            if !isSaving {
                Text(.habitsNotSaving)
            }
            ForEach(Array(habits.enumerated()), id: \.element.id) { index, habit in
                HStack(spacing: 12) {
                    Circle()
                        .fill(habit.color.color)
                        .frame(width: 10, height: 10)
                    Text(habit.name)
                        .lineLimit(1)
                        .tooltip(habit.name)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Group {
                        RowButton(title: "Move up", icon: "chevron.up") { move(habit.id, -1) }
                            .disabled(index == 0)
                        RowButton(title: "Move down", icon: "chevron.down") { move(habit.id, 1) }
                            .disabled(index == habits.count - 1)
                    }
                    .accessibilityValue(text.progress(index + 1, of: habits.count))
                    RowButton(title: "Edit", icon: "pencil") { edit(.habit(habit)) }
                    RowButton(title: "Remove", icon: "trash") { remove(habit) }
                }
                .padding(.leading, 16)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(habit.name)
            }
        }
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
