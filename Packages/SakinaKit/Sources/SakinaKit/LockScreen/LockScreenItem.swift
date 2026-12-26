import Foundation

public enum LockScreenTimer: Equatable, Sendable {
    case left(until: Date)
    case spent(since: Date)
    case paused(at: TimeInterval)
}

public enum LockScreenItem: Equatable, Sendable {
    case song(showsCover: Bool, timer: LockScreenTimer?)
    case radio(timer: LockScreenTimer?)
    case timer(LockScreenTimer)
    case timerFinished
    case headphones
    case charging(percent: Int)
    case adhan(SakinaPrayer, at: Date, isSounding: Bool)
}

public struct LockScreenPreferences: Equatable, Sendable {
    public var showsMedia: Bool
    public var showsTimer: Bool
    public var showsHeadphones: Bool
    public var showsCharging: Bool
    public var showsAdhan: Bool
    public var showsCover: Bool

    public init(
        showsMedia: Bool = true,
        showsTimer: Bool = true,
        showsHeadphones: Bool = true,
        showsCharging: Bool = true,
        showsAdhan: Bool = true,
        showsCover: Bool = true
    ) {
        self.showsMedia = showsMedia
        self.showsTimer = showsTimer
        self.showsHeadphones = showsHeadphones
        self.showsCharging = showsCharging
        self.showsAdhan = showsAdhan
        self.showsCover = showsCover
    }
}

public struct LockScreenFacts: Equatable, Sendable {
    public enum Media: Equatable, Sendable {
        case song(isFromMusicApp: Bool)
        case radio
    }

    public var media: Media?
    public var timer: LockScreenTimer?
    public var chargingPercent: Int?
    public var prayer: PrayerAlert?

    public init(
        media: Media? = nil,
        timer: LockScreenTimer? = nil,
        chargingPercent: Int? = nil,
        prayer: PrayerAlert? = nil
    ) {
        self.media = media
        self.timer = timer
        self.chargingPercent = chargingPercent
        self.prayer = prayer
    }
}

extension LockScreenItem {
    private static let activities: [NotchActivityID] = [
        .music, .focusTimer, .focusFinished, .headphones, .power, .adhan,
    ]

    public static func activities(
        showing facts: LockScreenFacts, _ preferences: LockScreenPreferences
    ) -> Set<NotchActivityID> {
        Set(activities.filter { LockScreenItem($0, sharesTimer: false, facts, preferences) != nil })
    }

    public init?(layout: NotchSlotLayout, facts: LockScreenFacts, preferences: LockScreenPreferences) {
        guard let id = layout.wings else { return nil }
        self.init(id, sharesTimer: layout.sharedTimer == .focusTimer, facts, preferences)
    }

    private init?(
        _ id: NotchActivityID, sharesTimer: Bool, _ facts: LockScreenFacts, _ preferences: LockScreenPreferences
    ) {
        let timer = preferences.showsTimer ? facts.timer : nil
        switch id {
        case .music:
            guard preferences.showsMedia, let media = facts.media else { return nil }
            let timer = sharesTimer ? timer : nil
            switch media {
            case .song(let isFromMusicApp):
                self = .song(showsCover: isFromMusicApp && preferences.showsCover, timer: timer)
            case .radio:
                self = .radio(timer: timer)
            }
        case .focusTimer:
            guard let timer else { return nil }
            self = .timer(timer)
        case .focusFinished:
            guard preferences.showsTimer else { return nil }
            self = .timerFinished
        case .headphones:
            guard preferences.showsHeadphones else { return nil }
            self = .headphones
        case .power:
            guard preferences.showsCharging, let percent = facts.chargingPercent else { return nil }
            self = .charging(percent: percent)
        case .adhan:
            guard preferences.showsAdhan else { return nil }
            switch facts.prayer {
            case .adhan(let event): self = .adhan(event.prayer, at: event.time, isSounding: true)
            case .silent(let event): self = .adhan(event.prayer, at: event.time, isSounding: false)
            case .lateNotice, nil: return nil
            }
        default:
            return nil
        }
    }
}

extension LockScreenTimer {
    public init?(_ session: FocusSession?, at now: NotchMoment) {
        guard let session, !session.isOver, session.phase != .waiting else { return nil }
        let remaining = session.remaining(at: now)
        let elapsed = session.elapsed(at: now)
        if session.isPaused {
            self = .paused(at: remaining?.rounded(.up) ?? elapsed.rounded(.down))
        } else if let remaining {
            self = .left(until: now.date.addingTimeInterval(remaining))
        } else {
            self = .spent(since: now.date.addingTimeInterval(-elapsed))
        }
    }

    public func firstTick(at now: Date) -> Date {
        switch self {
        case .left(let end): end.addingTimeInterval(-end.timeIntervalSince(now).rounded(.up))
        case .spent(let start): start.addingTimeInterval(now.timeIntervalSince(start).rounded(.down))
        case .paused: now
        }
    }

    public func seconds(at tick: Date) -> TimeInterval {
        switch self {
        case .left(let end): max(0, end.timeIntervalSince(tick).rounded())
        case .spent(let start): max(0, tick.timeIntervalSince(start).rounded())
        case .paused(let seconds): seconds
        }
    }
}
