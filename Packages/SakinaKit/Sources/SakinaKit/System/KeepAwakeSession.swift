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

public struct KeepAwakeSession: Equatable, Sendable {
    public enum End: Equatable, Sendable { case timeUp, lowBattery }

    public let length: KeepAwakeLength
    public let endsAt: Date?

    public init(length: KeepAwakeLength, startedAt: Date) {
        self.length = length
        endsAt = length.seconds.map(startedAt.addingTimeInterval)
    }

    public static func canStart(batteryPercent: Int?, isPluggedIn: Bool) -> Bool {
        guard let batteryPercent, !isPluggedIn else { return true }
        return batteryPercent >= 20
    }

    public func end(at now: Date, batteryPercent: Int?, isPluggedIn: Bool) -> End? {
        if let endsAt, now >= endsAt { return .timeUp }
        return Self.canStart(batteryPercent: batteryPercent, isPluggedIn: isPluggedIn) ? nil : .lowBattery
    }

    public func timeLeft(at now: Date) -> TimeInterval? {
        endsAt.map { max($0.timeIntervalSince(now), 0) }
    }
}
