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
            time ?? 0, kIOPMAssertionTimeoutActionRelease as CFString, &id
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
    private(set) var canStart = false

    private let readBattery: () -> BatteryUse?
    private let hold: (TimeInterval?) -> DisplayAssertion?
    private let currentDate: () -> Date
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var assertion: DisplayAssertion?
    @ObservationIgnored private var endTask: Task<Void, Never>?

    init(
        readBattery: @escaping () -> BatteryUse? = { SystemReader().battery() },
        hold: @escaping (TimeInterval?) -> DisplayAssertion? = DisplayAssertion.hold,
        now: @escaping () -> Date = { .now }
    ) {
        self.readBattery = readBattery
        self.hold = hold
        currentDate = now
    }

    var now: Date {
        currentDate()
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
    }

    func choose(_ length: KeepAwakeLength) {
        check()
        guard session?.length != length else { return stop() }
        guard canStart else { return }
        begin(KeepAwakeSession(length: length, startedAt: now))
    }

    func check() {
        let battery = readBattery()
        let isPluggedIn = battery?.isPluggedIn ?? true
        let canStart = KeepAwakeSession.canStart(batteryPercent: battery?.percent, isPluggedIn: isPluggedIn)
        if canStart != self.canStart {
            self.canStart = canStart
        }
        guard let session else { return }
        guard session.end(at: now, batteryPercent: battery?.percent, isPluggedIn: isPluggedIn) != nil else {
            armEnd()
            return
        }
        stop()
        if Defaults[.alertKeepAwakeEnded] {
            NotchSlotController.shared.post(.keepAwakeEnded(at: .now))
        }
    }

    private func begin(_ new: KeepAwakeSession) {
        guard let held = hold(new.timeLeft(at: now)) else { return }
        assertion?.release()
        assertion = held
        session = new
        armEnd()
        NotchSlotController.shared.withdraw(.keepAwakeEnded)
        NotchSlotController.shared.post(.keepAwake())
    }

    private func stop() {
        endTask?.cancel()
        endTask = nil
        assertion?.release()
        assertion = nil
        guard session != nil else { return }
        session = nil
        NotchSlotController.shared.withdraw(.keepAwake)
    }

    private func clockChanged() {
        check()
        guard let session, session.endsAt != nil else { return }
        begin(session)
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
