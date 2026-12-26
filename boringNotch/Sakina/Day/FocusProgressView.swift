import Defaults
import SakinaKit
import SwiftUI

struct FocusProgressView: View {
    let services: PlannerServices

    @Default(.focusGoalMinutes) private var goalMinutes

    private var worship: WorshipServices { .shared }

    var body: some View {
        let text = services.timeText
        let tracker = FocusController.shared.tracker
        let days = worship.clock.lastDays(7, at: worship.now).map {
            FocusDay(id: $0, seconds: tracker.focusSeconds(on: $0))
        }
        let today = days.last?.seconds ?? 0
        let goal = goalMinutes * 60
        let isSaving = services.store.isSaving
        HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                if isSaving {
                    Text("Daily goal")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.look(.secondary))
                } else {
                    NotSavingText(text: "Focus time isn't being saved right now.")
                }
                Text("\(text.timeSpent(today)) of \(text.timeSpent(goal))")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.look(.ink))
                ProgressTrack(fraction: Double(today) / Double(max(goal, 1)), tint: .visible(.focusOrange), height: 4)
                    .padding(.top, 5)
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            FocusWeekView(days: days, goal: goal, text: text)
                .frame(width: 150)
        }
    }
}
