import SakinaKit
import SwiftUI

struct HabitDetailView: View {
    static let dayCount = 30
    private static let columns = Array(repeating: GridItem(spacing: 5), count: 15)

    let shown: ShownHabit
    let days: [WorshipDay]
    let text: PrayerTimeText
    let isSaving: Bool
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                RoundArrow(symbol: "chevron.backward", label: "Back", action: close)
                HabitName(habit: shown.habit)
                    .fontWeight(.semibold)
                    .tooltip(shown.habit.name)
                Spacer(minLength: 0)
                if !isSaving {
                    NotSavingText(text: .habitsNotSaving)
                        .fixedSize()
                }
            }
            if let history = shown.history {
                let doneCount = history.doneCount(inLast: Self.dayCount)
                HStack(spacing: 18) {
                    stat(history.currentStreak, Text("Current streak"))
                    stat(history.longestStreak, Text("Longest streak"))
                    stat(doneCount, Text(String(
                        localized: "of the last \(text.number(Self.dayCount)) days (\(doneCount))", locale: text.locale
                    )))
                }
            }
            LazyVGrid(columns: Self.columns, spacing: 5) {
                ForEach(days, id: \.self) { day in
                    let cell = shown.history?.cell(on: day)
                    let date = text.day(day)
                    HabitSquare(cell: cell, color: shown.habit.color.color)
                        .frame(height: 22)
                        .contentShape(Rectangle())
                        .tooltip(date)
                        .accessibilityElement()
                        .accessibilityLabel(date)
                        .accessibilityValue(cell == .beforeAdded ? "" : cell?.spoken ?? "")
                        .accessibilityAddTraits(.isStaticText)
                }
            }
        }
    }

    private func stat(_ value: Int, _ caption: Text) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(text.number(value))
                .font(.system(size: 15, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.white)
            caption
                .font(.system(size: 11))
                .foregroundStyle(Color.prayerSecondary)
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}
