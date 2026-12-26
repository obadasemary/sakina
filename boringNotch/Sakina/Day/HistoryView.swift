import SakinaKit
import SwiftUI

struct HistoryView: View {
    private enum Part {
        case worship, tasks, focus
    }

    let history: DayHistory
    let text: PrayerTimeText
    let onScrollAreaHover: (Bool) -> Void

    @State private var scrollableParts: Set<Part> = []

    var body: some View {
        if history.isEmpty {
            QuietText(text: "Nothing recorded on this day.")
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
                quiet("No worship recorded.", title: worshipTitle, isRead: hasRead(.worship))
                    .placedAsQuietPart()
            } else {
                card(part, title: worshipTitle) {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(lines, id: \.self) { Text($0) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .tasks:
            if history.tasks.isEmpty {
                quiet("No tasks on this day.", title: DayPage.tasks.title, isRead: hasRead(.tasks))
                    .placedAsQuietPart()
            } else {
                card(part, title: DayPage.tasks.title) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(history.tasks, content: PastTask.init)
                    }
                }
            }
        case .focus:
            if !showsFocus, !showsHabits, hasRead(.focus) == hasRead(.habits) {
                quiet(
                    "No focus or habits on this day.",
                    title: [DayPage.focus.title, DayPage.habits.title].joined(separator: separator),
                    isRead: hasRead(.focus)
                )
                .placedAsQuietPart()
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
        if showsFocus {
            Text(text.timeSpent(history.focusSeconds))
                .monospacedDigit()
        } else {
            quiet("No focus recorded.", title: DayPage.focus.title, isRead: hasRead(.focus))
        }
    }

    @ViewBuilder
    private var habits: some View {
        if !showsHabits {
            quiet("No habits on this day.", title: DayPage.habits.title, isRead: hasRead(.habits))
        } else {
            FlowLayout(spacing: 6) {
                ForEach(history.habits) { habit in
                    let isDone = history.doneHabits.contains(habit.id)
                    HabitMark(color: habit.color.rgb, isDone: isDone)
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

    private var showsFocus: Bool {
        hasRead(.focus) && history.focusSeconds > 0
    }

    private var showsHabits: Bool {
        hasRead(.habits) ? !history.habits.isEmpty : !history.doneHabits.isEmpty
    }

    private var worshipTitle: String { String(localized: "Worship") }

    private var separator: String { String(localized: "list.separator", defaultValue: ", ") }

    private var worshipLines: [String] {
        var others = history.extras.map { "\u{2068}\($0.name)\u{2069}" }
        if history.quranPages > 0 {
            let pages = history.quranPages
            others.append(String(localized: "\(text.number(pages)) pages (\(pages))", locale: text.locale))
        }
        if history.tasbeeh > 0 {
            let count = history.tasbeeh
            others.append(String(localized: "\(text.number(count)) tasbeeh (\(count))", locale: text.locale))
        }
        var lines = [history.prayers.map(\.title), others].map { $0.joined(separator: separator) }
        if !history.sunnah.isEmpty {
            let sunnah = history.sunnah.map(\.title).joined(separator: separator)
            lines.insert(String(localized: "Sunnah: \(sunnah)"), at: 1)
        }
        return lines.filter { !$0.isEmpty }
    }

    private func hasRead(_ part: DayHistory.Part) -> Bool {
        !history.unreadParts.contains(part)
    }

    @ViewBuilder
    private func quiet(_ text: LocalizedStringKey, title: String, isRead: Bool) -> some View {
        if isRead {
            QuietText(text: text)
        } else {
            UnreadableText(title: title)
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
            ScrollArea(fadesTop: true, onOverflowChange: onOverflowChange) {
                VStack(alignment: .leading, spacing: 0) {
                    content
                }
                .font(.system(size: 12))
                .foregroundStyle(.look(.ink))
                .padding(.horizontal, CardMetrics.padding)
                .padding(.bottom, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.top, 7)
        .lookSurface(.card, in: RoundedRectangle(cornerRadius: CardMetrics.cornerRadius))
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
