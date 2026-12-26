import SakinaKit
import SwiftUI

@MainActor
final class LinkCleanedActivity: NotchActivityContent {
    let id = NotchActivityID.linkCleaned

    func wings(in context: NotchContext) -> NotchWings? {
        TimelyAlertWings(icon: "link", text: String(localized: "Link cleaned")) {
            TrackerCount(
                count: ClipboardController.shared.lastTrackerCount, text: PlannerServices.shared.timeText
            )
        }
        .sides(on: context.vm)
    }
}

extension PrayerTimeText {
    func trackers(_ count: Int) -> String {
        String(localized: "\(number(count)) trackers (\(count))", locale: locale)
    }
}

private struct TrackerCount: View {
    let count: Int
    let text: PrayerTimeText

    var body: some View {
        Text(text.trackers(count))
            .font(.system(size: 12))
            .foregroundStyle(Color.prayerSecondary)
            .lineLimit(1)
    }
}
