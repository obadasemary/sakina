import SakinaKit
import SwiftUI

struct FocusWeekView: View {
    private static let barHeight: CGFloat = 24
    private static let emptyHeight: CGFloat = 2

    let days: [FocusDay]
    let goal: Int
    let text: PrayerTimeText

    var body: some View {
        let longest = max(days.map(\.seconds).max() ?? 0, goal, 1)
        HStack(alignment: .bottom, spacing: 7) {
            ForEach(days) { day in
                let isToday = day.id == days.last?.id
                VStack(spacing: 1) {
                    UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                        .fill(.look(day.seconds == 0 ? .fill(.control) : .visible(.focusOrange)).opacity(day.seconds == 0 || isToday ? 1 : 0.42))
                        .frame(height: max(
                            Self.barHeight * Double(day.seconds) / Double(longest), Self.emptyHeight
                        ))
                        .frame(height: Self.barHeight, alignment: .bottom)
                    Text(text.weekdayLetter(day.id))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.look(isToday ? .ink : .secondary))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .help(Text(verbatim: "\(text.weekday(day.id)): \(text.timeSpent(day.seconds))"))
                .accessibilityElement()
                .accessibilityLabel(text.weekday(day.id))
                .accessibilityValue(text.timeSpent(day.seconds))
                .accessibilityAddTraits(.isStaticText)
            }
        }
    }
}

struct FocusDay: Identifiable {
    let id: WorshipDay
    let seconds: Int
}
