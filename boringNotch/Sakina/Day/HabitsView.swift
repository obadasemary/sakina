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
        let margin: CGFloat = isScrollable ? 12 : 0
        VStack(spacing: 0) {
            header
                .padding(.horizontal, margin)
            ScrollArea(fadesTop: true, onOverflowChange: { isScrollable = $0 }) {
                VStack(spacing: 0) {
                    ForEach(habits) { shown in
                        HabitRow(
                            shown: shown, cells: cells, text: text, open: { open(shown.id) },
                            toggle: { toggle(shown.id, $0) }
                        )
                    }
                }
                .padding(.horizontal, margin)
            }
        }
        .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
    }

    private var header: some View {
        HabitColumns {
            HStack(spacing: 8) {
                Text("Habits")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.look(.ink))
                if !isSaving {
                    NotSavingText(text: .habitsNotSaving)
                }
            }
        } week: {
            ForEach(days, id: \.self) { day in
                Text(text.weekdayLetter(day))
                    .font(.system(size: 10))
                    .foregroundStyle(.look(.secondary))
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }
        } streak: {
            EmptyView()
        }
        .lineLimit(1)
        .frame(height: 14)
        .padding(.bottom, 6)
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
                    HabitSquare(cell: state, color: habit.color.rgb)
                        .frame(width: 17, height: 17)
                        .overlay {
                            if cell.day == cells.last?.day {
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(.look(.secondary).opacity(0.85), lineWidth: 1.5)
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
                    .foregroundStyle(.look(.secondary))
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
                .fill(.look(.visible(habit.color.rgb)))
                .frame(width: 9, height: 9)
            Text(habit.name)
                .font(.system(size: 12.5))
                .foregroundStyle(.look(.ink))
        }
        .lineLimit(1)
    }
}

struct HabitSquare: View {
    let cell: HabitHistory.Cell?
    let color: RGB

    var body: some View {
        let square = RoundedRectangle(cornerRadius: 5)
        switch cell {
        case .done: square.fill(.look(.visible(color)))
        case .notDone: square.fill(.look(.fill(.control)))
        case .beforeAdded, nil: square.strokeBorder(.look(.fill(.control)), lineWidth: 1.5)
        }
    }
}

struct HabitCircle: View {
    let habit: Habit
    let isDone: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HabitMark(color: habit.color.rgb, isDone: isDone)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .tooltip(habit.name)
        .accessibilityLabel(habit.name)
        .accessibilityValue((isDone ? HabitHistory.Cell.done : .notDone).spoken)
    }
}

struct HabitMark: View {
    let color: RGB
    let isDone: Bool

    var body: some View {
        ZStack {
            if isDone {
                Circle()
                    .fill(.look(.visible(color)))
                Image(systemName: "checkmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.look(.inkOver(color)))
            } else {
                Circle()
                    .strokeBorder(.look(.visible(color)), lineWidth: 1.6)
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
    var rgb: RGB {
        switch self {
        case .blue: RGB(hex: 0x64A8FF)
        case .orange: .focusOrange
        case .green: .sakinaGreen
        case .purple: RGB(hex: 0xC08CFF)
        case .teal: RGB(hex: 0x46CDCD)
        case .yellow: RGB(hex: 0xF5D750)
        case .pink: RGB(hex: 0xFA96CD)
        case .indigo: RGB(hex: 0x7674F0)
        }
    }

    var color: Color { Color(rgb) }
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
