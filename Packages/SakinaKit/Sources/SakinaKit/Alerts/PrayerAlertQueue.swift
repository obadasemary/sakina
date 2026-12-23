public struct PrayerAlertQueue: Equatable, Sendable {
    private var adhan: PrayerEvent?
    private var silentAlerts: [PrayerEvent] = []
    private var lateNotices: [PrayerEvent] = []

    public init() {}

    public var current: PrayerAlert? {
        adhan.map(PrayerAlert.adhan)
            ?? silentAlerts.first.map(PrayerAlert.silent)
            ?? lateNotices.first.map(PrayerAlert.lateNotice)
    }

    public mutating func add(_ alert: PrayerAlert) {
        switch alert {
        case .adhan(let event): adhan = event
        case .silent(let event): silentAlerts.append(event)
        case .lateNotice(let event): lateNotices.append(event)
        }
    }

    public mutating func dismiss(_ alert: PrayerAlert) {
        switch alert {
        case .adhan(let event):
            if adhan == event { adhan = nil }
        case .silent(let event):
            silentAlerts.removeAll { $0 == event }
        case .lateNotice(let event):
            lateNotices.removeAll { $0 == event }
        }
    }
}
