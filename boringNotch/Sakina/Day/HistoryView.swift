import Defaults
import SakinaKit
import SwiftUI

struct HistoryView: View {
    private enum Part {
        case worship, tasks, focus
    }

    let history: DayHistory
    let isWorshipSaving: Bool
    let isPlannerSaving: Bool
    let text: PrayerTimeText
    let onScrollAreaHover: (Bool) -> Void

    @Default(.focusGoalMinutes) private var goalMinutes
    @State private var scrollableParts: Set<Part> = []

    var body: some View {
        if history.isEmpty {
            if isWorshipSaving && isPlannerSaving {
                QuietText(text: "Nothing recorded on this day.")
            }
        } else {
            CardRow(shares: [1.15, 1, 1]) {
                part(.worship)
                part(.tasks)
                part(.focus)
            }
            .onScrollAreaHover(whileScrollable: !scrollableParts.isEmpty, onScrollAreaHover)
        }
    }

    @ViewBuilder
    private func part(_ part: Part) -> some View {
        switch part {
        case .worship:
            let lines = worshipLines
            if lines.isEmpty {
                quiet("No worship recorded.", isKnown: isWorshipSaving)
            } else {
                card(part, title: String(localized: "Worship")) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(lines, id: \.self) { Text($0) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .tasks:
            if history.tasks.isEmpty {
                quiet("No tasks on this day.", isKnown: isPlannerSaving)
            } else {
                card(part, title: DayPage.tasks.title) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(history.tasks, content: PastTask.init)
                    }
                }
            }
        case .focus:
            if history.focusSeconds == 0, history.habits.isEmpty {
                quiet("No focus or habits on this day.", isKnown: isPlannerSaving)
            } else {
                card(part, title: DayPage.focus.title) {
                    focus
                    CardCaption(text: DayPage.habits.title)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, 8)
                        .padding(.bottom, 4)
                    habits
                }
            }
        }
    }

    @ViewBuilder
    private var focus: some View {
        if history.focusSeconds == 0 {
            QuietText(text: "No focus recorded.")
        } else {
            let goal = goalMinutes * 60
            Text("\(text.timeSpent(history.focusSeconds)) of \(text.timeSpent(goal))")
                .monospacedDigit()
            ProgressTrack(
                fraction: Double(history.focusSeconds) / Double(max(goal, 1)), tint: .dayFocus, height: 4
            )
            .padding(.top, 5)
        }
    }

    @ViewBuilder
    private var habits: some View {
        if history.habits.isEmpty {
            QuietText(text: "No habits on this day.")
        } else {
            FlowLayout(spacing: 6) {
                ForEach(history.habits) { habit in
                    let isDone = history.doneHabits.contains(habit.id)
                    HabitMark(color: habit.color.color, isDone: isDone)
                        .contentShape(Circle())
                        .tooltip(habit.name)
                        .accessibilityElement()
                        .accessibilityLabel(habit.name)
                        .accessibilityValue((isDone ? HabitHistory.Cell.done : .notDone).spoken)
                        .accessibilityAddTraits(.isStaticText)
                }
            }
        }
    }

    private var worshipLines: [String] {
        var others = history.sunnah.map(\.title) + history.extras.map { "\u{2068}\($0.name)\u{2069}" }
        if history.quranPages > 0 {
            let pages = history.quranPages
            others.append(String(localized: "\(text.number(pages)) pages (\(pages))", locale: text.locale))
        }
        if history.tasbeeh > 0 {
            let count = history.tasbeeh
            others.append(String(localized: "\(text.number(count)) tasbeeh (\(count))", locale: text.locale))
        }
        let separator = String(localized: "list.separator", defaultValue: ", ")
        return [history.prayers.map(\.title), others].filter { !$0.isEmpty }.map { $0.joined(separator: separator) }
    }

    @ViewBuilder
    private func quiet(_ text: LocalizedStringKey, isKnown: Bool) -> some View {
        if isKnown {
            QuietText(text: text)
                .padding(.horizontal, CardMetrics.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            Color.clear
        }
    }

    private func card(_ part: Part, title: String, @ViewBuilder content: () -> some View) -> some View {
        HistoryCard(title: title, onOverflowChange: { isScrollable in
            if isScrollable {
                scrollableParts.insert(part)
            } else {
                scrollableParts.remove(part)
            }
        }, content: content)
    }
}

private struct HistoryCard<Content: View>: View {
    let title: String
    let onOverflowChange: (Bool) -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            CardCaption(text: title)
                .padding(.horizontal, CardMetrics.padding)
                .accessibilityAddTraits(.isHeader)
            ScrollArea(fadesTop: true, background: .prayerCard, onOverflowChange: onOverflowChange) {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .font(.system(size: 12))
                .foregroundStyle(.white)
                .padding(.horizontal, CardMetrics.padding)
                .padding(.bottom, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.top, 7)
        .background(Color.prayerCard)
        .clipShape(RoundedRectangle(cornerRadius: CardMetrics.cornerRadius))
        .accessibilityElement(children: .contain)
    }
}

private struct PastTask: View {
    let task: PlannedTask

    var body: some View {
        HStack(spacing: 6) {
            MarkCircle(isMarked: task.isDone)
            Text(task.name)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
        .tooltip(task.name)
        .accessibilityElement()
        .accessibilityLabel(task.name)
        .accessibilityValue(task.isDone ? "Marked" : "Not marked")
        .accessibilityAddTraits(.isStaticText)
    }
}
