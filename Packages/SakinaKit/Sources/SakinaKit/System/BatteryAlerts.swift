import Foundation

public struct BatteryAlerts: Sendable {
    public enum Alert: Equatable, Sendable { case low(Int), full }

    private var hasRead = false
    private var warnedLevel: Int?
    private var isFullAnnounced = false

    public init() {}

    public mutating func update(percent: Int, isPluggedIn: Bool) -> Alert? {
        guard hasRead else {
            hasRead = true
            warnedLevel = isPluggedIn ? nil : Self.level(reachedBy: percent)
            isFullAnnounced = percent >= 100
            return nil
        }
        if isPluggedIn {
            warnedLevel = nil
            guard percent >= 100, !isFullAnnounced else { return nil }
            isFullAnnounced = true
            return .full
        }
        if percent < 100 { isFullAnnounced = false }
        guard let level = Self.level(reachedBy: percent), level < warnedLevel ?? .max else { return nil }
        warnedLevel = level
        return .low(level)
    }

    private static func level(reachedBy percent: Int) -> Int? {
        [10, 20].first { percent <= $0 }
    }
}

public struct PowerAlertSwitches: Equatable, Sendable {
    public var charger, low, full: Bool

    public init(oldSwitch: Bool?) {
        charger = oldSwitch ?? true
        low = oldSwitch ?? true
        full = false
    }

    public init?(movedFrom oldKey: String, to newKeys: [String], in defaults: UserDefaults, domain: String) {
        guard let stored = defaults.persistentDomain(forName: domain), newKeys.allSatisfy({ stored[$0] == nil })
        else { return nil }
        self.init(oldSwitch: stored[oldKey] as? Bool)
    }
}
