import Foundation

public enum PrayerAlert: Equatable, Sendable {
    case adhan(PrayerEvent)
    case lateNotice(PrayerEvent)

    public var event: PrayerEvent {
        switch self {
        case .adhan(let event), .lateNotice(let event): event
        }
    }
}

public struct PrayerAlertPlanner: Sendable {
    public static let adhanTolerance: TimeInterval = 60
    public static let noticeWindow: TimeInterval = 24 * 60 * 60

    private static let samePrayerWindow: TimeInterval = 12 * 60 * 60
    private static let rememberedAlerts = 16

    private var scheduler: PrayerScheduler?
    private var checkedUntil: Date
    private var isAsleep = false
    private var alerted: [PrayerEvent] = []

    public init(scheduler: PrayerScheduler?, now: Date) {
        self.scheduler = scheduler
        checkedUntil = now
    }

    public func nextFireDate(after now: Date) -> Date? {
        isAsleep ? nil : scheduler?.next(after: now)?.time
    }

    public mutating func timerFired(at now: Date) -> [PrayerAlert] {
        settle(at: now, reportsLate: true)
    }

    public mutating func clockChanged(at now: Date) -> [PrayerAlert] {
        settle(at: now, reportsLate: false)
    }

    public mutating func sleep(at now: Date) {
        guard !isAsleep else { return }
        isAsleep = true
        checkedUntil = now
    }

    public mutating func wake(at now: Date) -> [PrayerAlert] {
        isAsleep = false
        return settle(at: now, reportsLate: true)
    }

    public mutating func reschedule(_ newScheduler: PrayerScheduler?, at now: Date) -> [PrayerAlert] {
        defer { scheduler = newScheduler }
        return settle(at: now, reportsLate: true)
    }

    private mutating func settle(at now: Date, reportsLate: Bool) -> [PrayerAlert] {
        guard !isAsleep else { return [] }
        let start = max(checkedUntil, now.addingTimeInterval(-Self.noticeWindow))
        checkedUntil = now

        let due = (scheduler?.missed(from: start, to: now) ?? []).filter { !wasAlerted($0) }
        let alerts = due.compactMap { event -> PrayerAlert? in
            if event == due.last, now.timeIntervalSince(event.time) <= Self.adhanTolerance {
                return .adhan(event)
            }
            return reportsLate ? .lateNotice(event) : nil
        }
        alerted = (alerted + alerts.map(\.event)).suffix(Self.rememberedAlerts)
        return alerts
    }

    private func wasAlerted(_ event: PrayerEvent) -> Bool {
        alerted.contains {
            $0.prayer == event.prayer
                && abs($0.time.timeIntervalSince(event.time)) < Self.samePrayerWindow
        }
    }
}
