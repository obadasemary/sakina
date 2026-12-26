import SakinaKit
import SwiftUI

@MainActor
final class FocusTimerActivity: NotchActivityContent {
    let id = NotchActivityID.focusTimer

    func wings(in context: NotchContext) -> NotchWings? {
        let controller = FocusController.shared
        return controller.tracker.session.map { session in
            .sides(
                width: session.shownSeconds(at: controller.now) < PrayerTimeText.secondsPerHour ? 54 : 74,
                gap: context.vm.closedNotchSize.width + 10,
                leading: AnyView(FocusTimerIcon(session: session)),
                trailing: AnyView(FocusTimerTime(session: session, text: PlannerServices.shared.timeText))
            )
        }
    }
}

private struct FocusTimerIcon: View {
    let session: FocusSession

    var body: some View {
        Image(systemName: session.phase.icon)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.dayFocus)
            .opacity(session.dimming)
            .padding(.leading, 8)
            .accessibilityHidden(true)
    }
}

private struct FocusTimerTime: View {
    let session: FocusSession
    let text: PrayerTimeText

    var body: some View {
        FocusTicks(session: session) {
            time
        }
    }

    private var time: some View {
        let time = text.playbackTime(session.shownSeconds(at: FocusController.shared.now))
        return Text(time)
            .font(.system(size: 12, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(Color.dayFocus)
            .opacity(session.dimming)
            .fixedSize()
            .environment(\.layoutDirection, .leftToRight)
            .padding(.trailing, 4)
            .accessibilityLabel(session.spokenName)
            .accessibilityValue(time)
            .accessibilityAddTraits(session.isRunning ? .updatesFrequently : [])
    }
}

struct FocusTicks<Content: View>: View {
    private static var redrawDelay: TimeInterval { 0.02 }

    let session: FocusSession?
    @ViewBuilder let content: () -> Content

    var body: some View {
        if let session, session.isRunning {
            TimelineView(.periodic(from: nextSecond(of: session), by: 1)) { _ in
                content()
            }
        } else {
            content()
        }
    }

    private func nextSecond(of session: FocusSession) -> Date {
        let now = FocusController.shared.now
        let wait = session.remaining(at: now) ?? -session.elapsed(at: now)
        return .now.addingTimeInterval(wait - wait.rounded(.down) + Self.redrawDelay)
    }
}

extension FocusSession.Phase {
    var icon: String {
        switch self {
        case .focus, .waiting: "timer"
        case .shortBreak, .longBreak: "cup.and.saucer.fill"
        }
    }
}

extension FocusSession {
    var spokenName: String {
        switch (mode, phase) {
        case (_, .shortBreak), (_, .longBreak): spoken(String(localized: "Break"))
        case (.stopwatch, _): spoken(String(localized: "Stopwatch"))
        default: spoken(String(localized: "Focus"))
        }
    }

    func spoken(_ name: String) -> String {
        isPaused ? String(localized: "\(name), paused") : name
    }

    var dimming: Double {
        isPaused ? 0.5 : 1
    }

    func shownSeconds(at now: NotchMoment) -> TimeInterval {
        remaining(at: now)?.rounded(.up) ?? elapsed(at: now).rounded(.down)
    }
}

extension Color {
    static let dayFocus = Color(red: 255 / 255, green: 159 / 255, blue: 90 / 255)
}
