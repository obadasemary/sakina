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
                        .fill(color(of: day, isToday: isToday))
                        .frame(height: max(
                            Self.barHeight * Double(day.seconds) / Double(longest), Self.emptyHeight
                        ))
                        .frame(height: Self.barHeight, alignment: .bottom)
                    Text(text.weekdayLetter(day.id))
                        .font(.system(size: 9.5))
                        .foregroundStyle(isToday ? .white : Color.prayerSecondary)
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

    private func color(of day: FocusDay, isToday: Bool) -> Color {
        if day.seconds == 0 {
            .prayerControl
        } else {
            isToday ? .dayFocus : .dayFocus.opacity(0.42)
        }
    }
}

struct FocusDay: Identifiable {
    let id: WorshipDay
    let seconds: Int
}
