public enum ClockStyle: String, CaseIterable, Codable, Sendable {
    case horizon, digits, crescent, astrolabe, star, beads, mashrabiya, kufic, water, makkah, untilPrayer

    public var needsPrayerTimes: Bool {
        switch self {
        case .horizon, .astrolabe, .untilPrayer: true
        default: false
        }
    }
}

public enum ClockFont: String, CaseIterable, Codable, Sendable {
    case plain, rounded, plex
}
