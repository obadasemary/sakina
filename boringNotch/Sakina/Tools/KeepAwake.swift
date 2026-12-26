import AppKit
import Defaults
import IOKit.pwr_mgt
import Observation
import SakinaKit

struct DisplayAssertion {
    let release: () -> Void

    static func hold(for time: TimeInterval?) -> DisplayAssertion? {
        var id = IOPMAssertionID(kIOPMNullAssertionID)
        let result = IOPMAssertionCreateWithDescription(
            kIOPMAssertPreventUserIdleDisplaySleep as CFString, "Sakina: keep awake" as CFString, nil, nil, nil,
            (time ?? 0).rounded(.up), kIOPMAssertionTimeoutActionRelease as CFString, &id
        )
        guard result == kIOReturnSuccess else { return nil }
        return DisplayAssertion { IOPMAssertionRelease(id) }
    }
}

@MainActor
@Observable
final class KeepAwake {
    static let shared = KeepAwake()

    private(set) var session: KeepAwakeSession?
    private(set) var power = PowerState.unread

    private static let secondReadingDelay: Duration = .seconds(3)

    private let readPower: () -> PowerState
    private let hold: (TimeInterval?) -> DisplayAssertion?
    private let currentDate: () -> Date
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var assertion: DisplayAssertion?
    @ObservationIgnored private var endTask: Task<Void, Never>?
    @ObservationIgnored private var secondReadingTask: Task<Void, Never>?

    init(
        readPower: @escaping () -> PowerState = { SystemReader().power() },
        hold: @escaping (TimeInterval?) -> DisplayAssertion? = DisplayAssertion.hold,
        now: @escaping () -> Date = { .now }
    ) {
        self.readPower = readPower
        self.hold = hold
        currentDate = now
    }

    var now: Date {
        currentDate()
    }

    var canStart: Bool {
        KeepAwakeSession.canStart(on: power)
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        NSWorkspace.shared.notificationCenter.observe(NSWorkspace.didWakeNotification, for: self) { $0.check() }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.clockChanged() }
        NotificationCenter.default.observe(NSApplication.willTerminateNotification, for: self) { $0.stop() }
        _ = BatteryActivityManager.shared.addObserver { [weak self] _ in
            MainActor.assumeIsolated {
                self?.check()
            }
        }
        check()
    }

    func choose(_ length: KeepAwakeLength) {
        check()
        guard session?.length != length else { return stop() }
        guard canStart else { return }
        begin(KeepAwakeSession(length: length, startedAt: now))
    }

    func check() {
        check(isSecondReading: false)
    }

    private func check(isSecondReading: Bool) {
        let newPower = readPower()
        if newPower != power {
            power = newPower
        }
        guard let session else { return }
        guard session.end(at: now, on: power, isSecondReading: isSecondReading) == nil else { return end() }
        armEnd()
        armSecondReading()
    }

    private func end() {
        stop()
        if Defaults[.alertKeepAwakeEnded] {
            NotchSlotController.shared.post(.keepAwakeEnded(at: .now))
        }
    }

    @discardableResult
    private func begin(_ new: KeepAwakeSession) -> Bool {
        guard let held = hold(new.timeLeft(at: now)) else { return false }
        assertion?.release()
        assertion = held
        session = new
        armEnd()
        NotchSlotController.shared.withdraw(.keepAwakeEnded)
        NotchSlotController.shared.post(.keepAwake())
        return true
    }

    private func stop() {
        endTask?.cancel()
        endTask = nil
        secondReadingTask?.cancel()
        secondReadingTask = nil
        assertion?.release()
        assertion = nil
        guard session != nil else { return }
        session = nil
        NotchSlotController.shared.withdraw(.keepAwake)
    }

    private func clockChanged() {
        check()
        guard let session, session.endsAt != nil else { return }
        if !begin(session.renewed(at: now)) {
            end()
        }
    }

    private func armSecondReading() {
        guard power == .unread else {
            secondReadingTask?.cancel()
            secondReadingTask = nil
            return
        }
        guard secondReadingTask == nil else { return }
        secondReadingTask = Task { [weak self] in
            try? await Task.sleep(for: Self.secondReadingDelay)
            guard !Task.isCancelled else { return }
            self?.secondReadingTask = nil
            self?.check(isSecondReading: true)
        }
    }

    private func armEnd() {
        endTask?.cancel()
        endTask = nil
        guard let timeLeft = session?.timeLeft(at: now) else { return }
        endTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timeLeft), tolerance: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.check()
        }
    }
}
