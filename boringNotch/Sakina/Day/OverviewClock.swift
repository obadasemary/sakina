import Defaults
import SakinaKit
import SwiftUI

struct OverviewClock: View {
    let day: WorshipDay
    let now: Date
    let timeText: PrayerTimeText
    let hasEarlierDay: Bool
    let isSaving: Bool

    @Default(.hijriDayOffset) private var hijriDayOffset

    private var worship: WorshipServices { .shared }

    var body: some View {
        let text = worship.timeText
        HStack(spacing: 7) {
            RoundArrow(symbol: "chevron.backward", label: "Previous day") {}
                .disabled(!hasEarlierDay)
            Text(text.day(day))
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(.white)
            RoundArrow(symbol: "chevron.forward", label: "Next day") {}
                .disabled(true)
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
            Text(timeText.shortTime(now))
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .lineLimit(1)
        .frame(height: 18)
    }
}
