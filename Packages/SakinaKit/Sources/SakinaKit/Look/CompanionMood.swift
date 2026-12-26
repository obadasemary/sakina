import Foundation

public enum CompanionMood: Equatable, Sendable {
    case resting, beforePrayer, withDhikr, asleep
}

public enum CompanionPresence: String, CaseIterable, Codable, Sendable {
    case always, whenNeeded, never
}

public struct CompanionPlan: Sendable {
    private static let notice: TimeInterval = 10 * 60
    private static let lightsOut: TimeInterval = 2 * 60 * 60

    private let presence: CompanionPresence
    private let prayers: [Date]
    private let sleep: Date?
    private let wake: Date?

    public init(day: SkyDay?, presence: CompanionPresence) {
        self.presence = presence
        prayers = day.map { day in
            day.times.filter { $0.key != .sunrise }.values.sorted() + [day.nextFajr]
        } ?? []
        sleep = day?.times[.isha]?.addingTimeInterval(Self.lightsOut)
        wake = day?.nextFajr
    }

    public func mood(at now: Date, isDhikrShowing: Bool) -> CompanionMood? {
        let mood = isDhikrShowing ? .withDhikr : mood(at: now)
        switch presence {
        case .always: return mood
        case .whenNeeded: return mood == .withDhikr || mood == .beforePrayer ? mood : nil
        case .never: return nil
        }
    }

    public func nextChange(after now: Date) -> Date? {
        guard presence != .never else { return nil }
        let changes = prayers.map { $0.addingTimeInterval(-Self.notice) } + prayers + [sleep].compactMap { $0 }
        return changes.filter { $0 > now }.min()
    }

    private func mood(at now: Date) -> CompanionMood {
        if prayers.contains(where: { $0.addingTimeInterval(-Self.notice) <= now && now < $0 }) {
            return .beforePrayer
        }
        if let sleep, let wake, sleep <= now, now < wake {
            return .asleep
        }
        return .resting
    }
}
