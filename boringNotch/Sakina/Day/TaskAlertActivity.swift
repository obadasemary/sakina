import Defaults
import SakinaKit
import SwiftUI

@MainActor
final class TaskAlertActivity: NotchActivityContent {
    let id = NotchActivityID.taskStart

    private static let icon = "checklist"

    private var soundRule = AlertSoundRule<TaskAlert.ID>()
    private var shownAlert: TaskAlert.ID?

    private var services: PlannerServices { .shared }

    func wings(in context: NotchContext) -> NotchWings? {
        services.alert.map { alert in
            TimelyAlertWings(icon: Self.icon, text: services.timeText.shortTime(alert.start)) {
                okButton(for: alert)
            }
            .sides(on: context.vm)
        }
    }

    func row(in context: NotchContext) -> AnyView? {
        services.alert.map { alert in
            AnyView(TimelyAlertRow(
                title: alert.task.name,
                detail: services.timeText.range(from: alert.start, to: alert.end),
                gap: context.vm.alertGap
            ) {})
        }
    }

    func header(in context: NotchContext) -> AnyView? {
        services.alert.map { alert in
            AnyView(TimelyAlertHeader(
                icon: Self.icon, text: services.timeText.shortTime(alert.start), title: alert.task.name
            ) {
                okButton(for: alert)
            })
        }
    }

    func shown() {
        guard let alert = services.alertShown() else { return }
        shownAlert = alert.id
        let plays = soundRule.shouldPlay(
            for: alert.id, isOn: Defaults[.taskAlertSound], isAdhanSounding: AdhanController.shared.isAdhanSounding
        )
        if plays {
            AlertSound.play()
        }
    }

    func ended(_ reason: NotchEndReason) {
        switch reason {
        case .expired:
            guard let shownAlert else { return }
            services.finishAlert(shownAlert)
        case .waitedTooLong:
            services.alertWaitedTooLong()
        case .skipped:
            break
        }
    }

    private func okButton(for alert: TaskAlert) -> NotchAlertButton {
        NotchAlertButton(title: Text(String(localized: "timelyAlert.ok", defaultValue: "OK"))) { [services] in
            services.finishAlert(alert.id)
        }
    }
}
