import Foundation

public enum KeepAwakeLength: CaseIterable, Sendable {
    case halfHour, hour, twoHours, untilStopped

    var seconds: TimeInterval? {
        switch self {
        case .halfHour: 1800
        case .hour: 3600
        case .twoHours: 7200
        case .untilStopped: nil
        }
    }
}

public enum PowerState: Equatable, Sendable {
    case noBattery, unread
    case battery(percent: Int, isPluggedIn: Bool)

    public init(battery: BatteryUse?, hasBattery: Bool) {
        if let battery {
            self = .battery(percent: battery.percent, isPluggedIn: battery.isPluggedIn)
        } else {
            self = hasBattery ? .unread : .noBattery
        }
    }
}

public struct KeepAwakeSession: Equatable, Sendable {
    public enum End: Equatable, Sendable { case timeUp, lowBattery }

    public let length: KeepAwakeLength
    public let endsAt: Date?

    public init(length: KeepAwakeLength, startedAt: Date) {
        self.length = length
        endsAt = length.seconds.map(startedAt.addingTimeInterval)
    }

    public static func canStart(on power: PowerState) -> Bool {
        switch power {
        case .noBattery: true
        case .unread: false
        case .battery(let percent, let isPluggedIn): isPluggedIn || percent >= 20
        }
    }

    public func end(at now: Date, on power: PowerState, isSecondReading: Bool = false) -> End? {
        if let endsAt, now >= endsAt { return .timeUp }
        if power == .unread, !isSecondReading { return nil }
        return Self.canStart(on: power) ? nil : .lowBattery
    }

    public func renewed(at now: Date) -> KeepAwakeSession {
        let latest = KeepAwakeSession(length: length, startedAt: now)
        guard let endsAt, let latestEnd = latest.endsAt, endsAt > latestEnd else { return self }
        return latest
    }

    public func timeLeft(at now: Date) -> TimeInterval? {
        endsAt.map { max($0.timeIntervalSince(now), 0) }
    }
}
