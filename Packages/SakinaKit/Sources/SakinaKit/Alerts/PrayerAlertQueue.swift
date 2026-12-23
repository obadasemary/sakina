public struct PrayerAlertQueue: Equatable, Sendable {
    private var adhan: PrayerEvent?
    private var lateNotices: [PrayerEvent] = []

    public init() {}

    public var current: PrayerAlert? {
        if let adhan { return .adhan(adhan) }
        return lateNotices.first.map(PrayerAlert.lateNotice)
    }

    public mutating func add(_ alert: PrayerAlert) {
        switch alert {
        case .adhan(let event): adhan = event
        case .lateNotice(let event): lateNotices.append(event)
        }
    }

    public mutating func dismissCurrent() {
        if adhan != nil {
            adhan = nil
        } else if !lateNotices.isEmpty {
            lateNotices.removeFirst()
        }
    }
}
