import AppKit
import Defaults
import Observation
import SakinaKit
import SwiftUI

@MainActor
@Observable
final class FocusController {
    static let shared: FocusController = {
        let store = PlannerServices.shared.store
        #if DEBUG
        let clock = LaunchClock.shared
        return FocusController(store: store, now: {
            let now = NotchMoment.now
            return NotchMoment(date: clock?.date(at: now.date) ?? now.date, awakeTime: now.awakeTime)
        })
        #else
        return FocusController(store: store)
        #endif
    }()

    let tracker: FocusTracker
    private(set) var finished: FocusSession.Event?

    private static let longestShortCountdown: TimeInterval = 3599

    private let currentMoment: () -> NotchMoment
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isAsleep = false
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    @ObservationIgnored private var postedTimer: NotchRequest?
    @ObservationIgnored private var postedAlert: (event: FocusSession.Event, request: NotchRequest)?

    init(
        store: PlannerStore,
        clock: @escaping @MainActor () -> WorshipClock = { WorshipServices.shared.clock },
        now: @escaping () -> NotchMoment = { .now }
    ) {
        tracker = FocusTracker(store: store, clock: { clock() }, now: now)
        currentMoment = now
    }

    var now: NotchMoment {
        currentMoment()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.observe(NSWorkspace.willSleepNotification, for: self) { $0.willSleep() }
        workspace.observe(NSWorkspace.didWakeNotification, for: self) { $0.didWake() }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.advance() }
        NotificationCenter.default.observe(NSApplication.willTerminateNotification, for: self) { $0.quit() }
        update(tracker.restore())
    }

    func startFocus(for taskName: String?) {
        change { tracker in
            guard tracker.canStartFocus else { return }
            Defaults[.focusMode] = .pomodoro
            tracker.start(.pomodoro(Defaults[.focusLengths]), taskName: taskName)
        }
    }

    func change(_ change: (FocusTracker) -> Void) {
        guard !isAsleep else { return }
        let events = tracker.advance()
        change(tracker)
        update(events)
    }

    func alertShown() -> FocusSession.Event? {
        isAsleep ? nil : finished
    }

    func alertWaitedTooLong() {
        guard let postedAlert, case .wait(let end?) = postedAlert.request.whenBlocked, end <= .now else { return }
        finishAlert(postedAlert.event)
    }

    func finishAlert(_ event: FocusSession.Event) {
        guard !isAsleep, finished == event else { return }
        show(nil)
        updateNotch()
    }

    private func willSleep() {
        isAsleep = true
        tracker.sleep()
        update([])
    }

    private func didWake() {
        isAsleep = false
        advance()
    }

    private func quit() {
        wakeTask?.cancel()
        tracker.quit()
    }

    private func advance() {
        guard !isAsleep else { return }
        update(tracker.advance())
    }

    private func update(_ events: [FocusSession.Event]) {
        let newest = events.last ?? finished
        show(newest.flatMap { tracker.session.isJustAfter($0) ? $0 : nil })
        arm()
        updateNotch()
    }

    private func show(_ event: FocusSession.Event?) {
        guard finished != event else { return }
        withAnimation(NotchMotion.animation(.smooth)) {
            finished = event
        }
    }

    private func arm() {
        wakeTask?.cancel()
        wakeTask = nil
        guard !isAsleep, let delay = nextDelay else { return }
        wakeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay), tolerance: .milliseconds(100), clock: .suspending)
            guard !Task.isCancelled else { return }
            self?.advance()
        }
    }

    private var nextDelay: TimeInterval? {
        guard let delay = tracker.nextWake else { return nil }
        guard let remaining = tracker.session?.remaining(at: now), remaining > Self.longestShortCountdown else {
            return delay
        }
        return min(delay, remaining - Self.longestShortCountdown)
    }

    private func updateNotch() {
        updateTimer()
        updateAlert()
    }

    private func updateTimer() {
        let request = NotchRequest.focusTimer(tracker.session)
        guard request != postedTimer else { return }
        postedTimer = request
        if let request {
            NotchSlotController.shared.post(request)
        } else {
            NotchSlotController.shared.withdraw(.focusTimer)
        }
    }

    private func updateAlert() {
        let event = isAsleep ? nil : finished
        guard postedAlert?.event != event else { return }
        if let event {
            let age = now.date.timeIntervalSince(event.at)
            let request = NotchRequest.focusFinished(at: .now.addingTimeInterval(-age))
            postedAlert = (event, request)
            NotchSlotController.shared.post(request)
        } else {
            postedAlert = nil
            NotchSlotController.shared.withdraw(.focusFinished)
        }
    }
}

private extension FocusSession? {
    func isJustAfter(_ event: FocusSession.Event) -> Bool {
        switch event.ending {
        case .focus: self?.phase == .shortBreak || self?.phase == .longBreak
        case .shortBreak, .longBreak: self?.phase == .waiting
        case .timer: self == nil
        }
    }
}
