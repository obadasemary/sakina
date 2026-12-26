import Defaults
import SakinaKit
import SwiftUI

struct OverviewClock: View {
    private static let dateWidth: CGFloat = 162

    let day: WorshipDay
    let now: Date
    let timeText: PrayerTimeText
    let isToday: Bool
    let hasEarlierDay: Bool
    let isSaving: Bool
    let show: (WorshipDay) -> Void
    let returnToToday: () -> Void

    @Default(.hijriDayOffset) private var hijriDayOffset

    private var worship: WorshipServices { .shared }

    var body: some View {
        let text = worship.timeText
        HStack(spacing: 7) {
            RoundArrow(symbol: "chevron.backward", label: "Previous day") { show(day.adding(-1)) }
                .disabled(!hasEarlierDay)
            Text(text.day(day))
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.white)
                .frame(minWidth: Self.dateWidth)
            RoundArrow(symbol: "chevron.forward", label: "Next day") { show(day.adding(1)) }
                .disabled(isToday)
            if isSaving {
                Text(HijriDate.string(
                    for: day, timeZone: worship.timeZone, locale: text.locale, dayOffset: hijriDayOffset
                ))
                .font(.system(size: 11))
                .foregroundStyle(Color.prayerSecondary)
            } else {
                NotSavingText()
            }
            Spacer(minLength: 0)
            if isToday {
                Text(timeText.shortTime(now))
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            } else {
                todayButton
            }
        }
        .lineLimit(1)
        .frame(height: 18)
    }

    private var todayButton: some View {
        Button(action: returnToToday) {
            Text("Today")
                .font(.system(size: 11))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 18)
                .background(Color.prayerControl, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
