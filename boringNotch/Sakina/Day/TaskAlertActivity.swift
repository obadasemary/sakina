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
            ) {
                startButton(for: alert)
            })
        }
    }

    func header(in context: NotchContext) -> AnyView? {
        services.alert.map { alert in
            let start = startButton(for: alert)
            return AnyView(TimelyAlertHeader(icon: start == nil ? Self.icon : nil, title: alert.task.name) {
                start
                okButton(for: alert, isCompact: start != nil)
            })
        }
    }

    func shown() {
        Task { announce() }
    }

    private func announce() {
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

    private func startButton(for alert: TaskAlert) -> TimelyAlertStartButton? {
        guard FocusController.shared.tracker.canStartFocus else { return nil }
        return TimelyAlertStartButton { [services] in
            FocusController.shared.startFocus(for: alert.task.name)
            services.finishAlert(alert.id)
        }
    }

    private func okButton(for alert: TaskAlert, isCompact: Bool = false) -> TimelyAlertOKButton {
        TimelyAlertOKButton(isCompact: isCompact) { [services] in
            services.finishAlert(alert.id)
        }
    }
}
