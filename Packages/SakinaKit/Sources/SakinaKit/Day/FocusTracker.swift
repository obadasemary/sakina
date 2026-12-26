import Foundation
import Observation

@MainActor @Observable
public final class FocusTracker {
    private static let saveInterval: TimeInterval = 60

    public private(set) var session: FocusSession?
    private var day = WorshipDay(id: "")

    private let store: PlannerStore
    private let clock: () -> WorshipClock
    private let now: () -> NotchMoment

    public init(store: PlannerStore, clock: @escaping () -> WorshipClock, now: @escaping () -> NotchMoment) {
        self.store = store
        self.clock = clock
        self.now = now
    }

    public var canStartFocus: Bool {
        session.map(Self.givesWay) ?? true
    }

    public var nextWake: TimeInterval? {
        guard let session else { return nil }
        let now = now()
        guard session.settled(at: now).events.isEmpty else { return 0 }
        guard session.isRunning else { return nil }
        let sinceSave = session.elapsed(at: now).truncatingRemainder(dividingBy: Self.saveInterval)
        return min(session.nextChange(at: now) ?? .infinity, Self.saveInterval - sinceSave)
    }

    public func focusSeconds(on day: WorshipDay) -> Int {
        guard day == self.day, let stretch = session?.latestStretch(at: now()) else {
            return store.focusSeconds(on: day)
        }
        return store.focusSeconds(on: day, without: stretch.id) + stretch.seconds
    }

    public func start(_ mode: FocusSession.Mode, taskName: String?) {
        let now = now()
        let last = session?.settled(at: now).session
        guard last.map(Self.givesWay) ?? true else { return }
        replaceSession(with: FocusSession(mode, taskName: taskName, at: now), at: now)
    }

    public func startNextFocus() {
        let now = now()
        guard var next = session?.settled(at: now).session, next.phase == .waiting else { return }
        next.startNextFocus(at: now)
        replaceSession(with: next, at: now)
    }

    public func pause() {
        change { $0.pause(at: $1) }
    }

    public func resume() {
        let now = now()
        guard var next = session, next.isPaused, next.stretch(at: now) != nil, clock().day(at: now.date) > day else {
            return change { $0.resume(at: $1) }
        }
        next.resume(at: now, inNewStretch: true)
        replaceSession(with: next, at: now)
    }

    public func sleep() {
        change { $0.sleep(at: $1) }
    }

    public func quit() {
        sleep()
        store.saveWaitingChanges()
    }

    public func end() {
        guard let session else { return }
        store.save(session.latestStretch(at: now()), nil, on: day)
        self.session = nil
    }

    public func advance() -> [FocusSession.Event] {
        let now = now()
        guard let session, session.settled(at: now).session != session else { return [] }
        return settle(session, at: now)
    }

    public func restore() -> [FocusSession.Event] {
        guard session == nil, let saved = store.savedSession else { return [] }
        var session = saved.session
        session.sleep(at: NotchMoment(date: saved.savedAt, awakeTime: saved.awakeTime))
        day = WorshipDay(id: saved.day)
        return settle(session, at: now())
    }

    private static func givesWay(_ session: FocusSession) -> Bool {
        session.phase == .waiting || session.isOver
    }

    private func settle(_ session: FocusSession, at now: NotchMoment) -> [FocusSession.Event] {
        let (next, events) = session.settled(at: now)
        self.session = next.isOver ? nil : next
        store.save(session.latestStretch(at: now), self.session.map { saved($0, at: now) }, on: day)
        return events.filter { now.date.timeIntervalSince($0.at) <= FocusSession.Event.longestDelay }
    }

    private func change(_ change: (inout FocusSession, NotchMoment) -> Void) {
        guard var session else { return }
        let now = now()
        change(&session, now)
        self.session = session
        store.save(session.latestStretch(at: now), saved(session, at: now), on: day)
    }

    private func replaceSession(with next: FocusSession, at now: NotchMoment) {
        let stretch = session?.latestStretch(at: now)
        let lastDay = day
        session = next
        day = clock().day(at: now.date)
        store.save(stretch, saved(next, at: now), on: lastDay)
    }

    private func saved(_ session: FocusSession, at now: NotchMoment) -> SavedFocusSession {
        SavedFocusSession(session: session, day: day.id, savedAt: now.date, awakeTime: now.awakeTime)
    }
}

private extension FocusSession {
    func settled(at now: NotchMoment) -> (session: FocusSession, events: [Event]) {
        var session = self
        let events = session.advance(to: now)
        return (session, events)
    }

    func latestStretch(at now: NotchMoment) -> Stretch? {
        let (session, events) = settled(at: now)
        return events.compactMap(\.stretch).last ?? session.stretch(at: now)
    }
}
