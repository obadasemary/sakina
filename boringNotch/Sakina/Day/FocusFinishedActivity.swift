import Defaults
import SakinaKit
import SwiftUI

@MainActor
final class FocusFinishedActivity: NotchActivityContent {
    let id = NotchActivityID.focusFinished

    private var soundRule = AlertSoundRule<FocusSession.Event>()
    private var shownEvent: FocusSession.Event?

    private var controller: FocusController { .shared }

    func wings(in context: NotchContext) -> NotchWings? {
        controller.finished.map { event in
            TimelyAlertWings(
                icon: event.icon, tint: .visible(.focusOrange), text: PlannerServices.shared.timeText.shortTime(event.at)
            ) {
                okButton(for: event)
            }
            .sides(on: context.vm)
        }
    }

    func row(in context: NotchContext) -> AnyView? {
        controller.finished.map { event in
            AnyView(TimelyAlertRow(title: event.title, detail: event.timedTask, gap: context.vm.alertGap) {
                startButton(for: event)
            })
        }
    }

    func header(in context: NotchContext) -> AnyView? {
        controller.finished.map { event in
            let start = startButton(for: event)
            let hasRoom = start == nil && event.timedTask == nil
            return AnyView(TimelyAlertHeader(
                icon: hasRoom ? event.icon : nil, tint: .visible(.focusOrange), title: event.title, detail: event.timedTask
            ) {
                start
                okButton(for: event, isCompact: start != nil)
            })
        }
    }

    func shown() {
        Task { announce() }
    }

    private func announce() {
        guard let event = controller.alertShown() else { return }
        shownEvent = event
        let plays = soundRule.shouldPlay(
            for: event, isOn: Defaults[.focusSound], isAdhanSounding: AdhanController.shared.isAdhanSounding
        )
        if plays {
            AlertSound.play()
        }
    }

    func ended(_ reason: NotchEndReason) {
        switch reason {
        case .expired:
            guard let shownEvent else { return }
            controller.finishAlert(shownEvent)
        case .waitedTooLong:
            controller.alertWaitedTooLong()
        case .skipped:
            break
        }
    }

    private func startButton(for event: FocusSession.Event) -> TimelyAlertStartButton? {
        guard event.ending == .shortBreak || event.ending == .longBreak else { return nil }
        return TimelyAlertStartButton { [controller] in
            controller.startNextFocus()
        }
    }

    private func okButton(for event: FocusSession.Event, isCompact: Bool = false) -> TimelyAlertOKButton {
        TimelyAlertOKButton(isCompact: isCompact) { [controller] in
            controller.finishAlert(event)
        }
    }
}

private extension FocusSession.Event {
    var icon: String {
        ending == .focus ? FocusSession.Phase.shortBreak.icon : FocusSession.Phase.focus.icon
    }

    var title: String {
        switch ending {
        case .focus: String(localized: "Time for a break")
        case .shortBreak, .longBreak: String(localized: "Break is over")
        case .timer: String(localized: "Time is up")
        }
    }

    var timedTask: String? {
        ending == .timer ? stretch?.taskName : nil
    }
}
