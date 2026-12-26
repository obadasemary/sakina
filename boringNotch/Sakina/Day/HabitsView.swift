import SakinaKit
import SwiftUI

struct HabitsView: View {
    let services: PlannerServices
    let dayState: DayNotchState
    let onScrollAreaHover: (Bool) -> Void

    private var worship: WorshipServices { .shared }

    var body: some View {
        let today = worship.today
        let habits = services.store.habits(on: today).map {
            ShownHabit(habit: $0, history: services.store.history(of: $0.id, today: today))
        }
        let isSaving = services.store.isSaving
        Group {
            if let chosen = habits.first(where: { $0.id == dayState.chosenHabit }) {
                HabitDetailView(
                    shown: chosen, days: worship.clock.lastDays(HabitDetailView.dayCount, at: worship.now),
                    text: services.timeText, isSaving: isSaving, close: { dayState.chosenHabit = nil }
                )
            } else if !habits.isEmpty {
                HabitList(
                    habits: habits, days: worship.clock.lastDays(7, at: worship.now), text: services.timeText,
                    isSaving: isSaving, open: { dayState.chosenHabit = $0 }, toggle: toggle,
                    onScrollAreaHover: onScrollAreaHover
                )
            } else if isSaving {
                PageMessage(icon: DayPage.habits.icon, title: "No habits yet.", button: "Add a habit") {
                    SettingsNavigation.shared.showDaySettings()
                }
            } else {
                NotSavingText(text: .habitsNotSaving)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { worship.refresh() }
    }

    private func toggle(_ id: Habit.ID, on day: WorshipDay) {
        worship.refresh()
        services.store.toggleHabit(id, on: day, today: worship.today)
    }
}

struct ShownHabit: Identifiable {
    let habit: Habit
    let history: HabitHistory?

    var id: Habit.ID { habit.id }
}

private struct HabitList: View {
    let habits: [ShownHabit]
    let days: [WorshipDay]
    let text: PrayerTimeText
    let isSaving: Bool
    let open: (Habit.ID) -> Void
    let toggle: (Habit.ID, WorshipDay) -> Void
    let onScrollAreaHover: (Bool) -> Void

    @State private var isScrollable = false

    var body: some View {
        let cells = days.map { DayCell(day: $0, date: text.day($0)) }
        ScrollArea(onOverflowChange: { isScrollable = $0 }) {
            LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                Section {
                    VStack(spacing: 0) {
                        ForEach(habits) { shown in
                            HabitRow(
                                shown: shown, cells: cells, text: text, open: { open(shown.id) },
                                toggle: { toggle(shown.id, $0) }
                            )
                        }
                    }
                } header: {
                    header
                }
            }
            .padding(.horizontal, isScrollable ? 12 : 0)
        }
        .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
    }

    private var header: some View {
        HabitColumns {
            HStack(spacing: 8) {
                Text("Habits")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                if !isSaving {
                    NotSavingText(text: .habitsNotSaving)
                }
            }
        } week: {
            ForEach(days, id: \.self) { day in
                Text(text.weekdayLetter(day))
                    .font(.system(size: 10))
                    .foregroundStyle(Color.prayerSecondary)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }
        } streak: {
            EmptyView()
        }
        .lineLimit(1)
        .frame(height: 14)
        .padding(.bottom, 6)
        .background(.black)
    }
}

private struct DayCell: Identifiable {
    let day: WorshipDay
    let date: String

    var id: WorshipDay { day }
}

private struct HabitRow: View {
    let shown: ShownHabit
    let cells: [DayCell]
    let text: PrayerTimeText
    let open: () -> Void
    let toggle: (WorshipDay) -> Void

    var body: some View {
        let habit = shown.habit
        HabitColumns {
            Button(action: open) {
                HabitName(habit: habit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .tooltip(habit.name)
        } week: {
            ForEach(cells) { cell in
                let state = shown.history?.cell(on: cell.day)
                Button {
                    toggle(cell.day)
                } label: {
                    HabitSquare(cell: state, color: habit.color.color)
                        .frame(width: 17, height: 17)
                        .overlay {
                            if cell.day == cells.last?.day {
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Color.prayerSecondary.opacity(0.85), lineWidth: 1.5)
                                    .padding(-3)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .tooltip(cell.date)
                .accessibilityLabel(Text("\(habit.name), \(cell.date)"))
                .accessibilityValue(state?.spoken ?? "")
            }
        } streak: {
            if let streak = shown.history?.currentStreak {
                Text(text.dayCount(streak))
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(Color.prayerSecondary)
                    .accessibilityLabel("Current streak")
                    .accessibilityValue(text.dayCount(streak))
            }
        }
        .lineLimit(1)
        .frame(height: 29)
    }
}

private struct HabitColumns<Name: View, Week: View, Streak: View>: View {
    @ViewBuilder let name: Name
    @ViewBuilder let week: Week
    @ViewBuilder let streak: Streak

    var body: some View {
        HStack(spacing: 12) {
            name
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 0) {
                week
            }
            .frame(width: 158)
            ZStack {
                streak
            }
            .frame(width: 74, alignment: .trailing)
        }
    }
}

struct HabitName: View {
    let habit: Habit

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(habit.color.color)
                .frame(width: 9, height: 9)
            Text(habit.name)
                .font(.system(size: 12.5))
                .foregroundStyle(.white)
        }
        .lineLimit(1)
    }
}

struct HabitSquare: View {
    let cell: HabitHistory.Cell?
    let color: Color

    var body: some View {
        let square = RoundedRectangle(cornerRadius: 5)
        switch cell {
        case .done: square.fill(color)
        case .notDone: square.fill(Color.prayerControl)
        case .beforeAdded, nil: square.strokeBorder(Color.prayerControl, lineWidth: 1.5)
        }
    }
}

struct HabitCircle: View {
    let habit: Habit
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HabitMark(color: habit.color.color, isDone: isDone)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .tooltip(habit.name)
        .accessibilityLabel(habit.name)
        .accessibilityValue((isDone ? HabitHistory.Cell.done : .notDone).spoken)
    }
}

struct HabitMark: View {
    let color: Color
    let isDone: Bool

    var body: some View {
        ZStack {
            if isDone {
                Circle()
                    .fill(color)
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.black)
            } else {
                Circle()
                    .strokeBorder(color, lineWidth: 1.6)
            }
        }
        .frame(width: 17, height: 17)
    }
}

extension HabitHistory.Cell {
    var spoken: String {
        switch self {
        case .done: String(localized: "habit.done", defaultValue: "Done")
        case .notDone, .beforeAdded: String(localized: "habit.notDone", defaultValue: "Not done")
        }
    }
}

extension HabitColor {
    var color: Color {
        switch self {
        case .blue: Color(red: 100 / 255, green: 168 / 255, blue: 255 / 255)
        case .orange: .dayFocus
        case .green: .prayerGreen
        case .purple: Color(red: 192 / 255, green: 140 / 255, blue: 255 / 255)
        case .teal: Color(red: 70 / 255, green: 205 / 255, blue: 205 / 255)
        case .yellow: Color(red: 245 / 255, green: 215 / 255, blue: 80 / 255)
        case .pink: Color(red: 250 / 255, green: 150 / 255, blue: 205 / 255)
        case .indigo: Color(red: 118 / 255, green: 116 / 255, blue: 240 / 255)
        }
    }
}

extension View {
    func tooltip(_ text: String) -> some View {
        help(text)
            .accessibilityHint("")
    }
}

extension LocalizedStringKey {
    static var habitsNotSaving: LocalizedStringKey { "Habits aren't being saved right now." }
}

private extension PrayerTimeText {
    func dayCount(_ days: Int) -> String {
        String(localized: "\(number(days)) days (\(days))", locale: locale)
    }
}
