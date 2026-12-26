import Foundation
import Testing
@testable import SakinaKit

@MainActor
final class FocusTrackerTests {
    private let folder = FileManager.default.temporaryDirectory
        .appending(path: "FocusTrackerTests-\(UUID().uuidString)")
    private let zone: TimeZone
    private let scheduler = PrayerScheduler(
        location: PrayerLocation(
            latitude: 30.0444, longitude: 31.2357,
            timeZoneID: "Africa/Cairo", countryCode: "EG", displayName: "Cairo"
        ),
        settings: PrayerSettings(preset: .egypt)
    )
    private let time: TestTime
    private let yesterday = WorshipDay(id: "2027-01-14")
    private let today = WorshipDay(id: "2027-01-15")
    private let tomorrow = WorshipDay(id: "2027-01-16")

    private var url: URL { folder.appending(path: "Sakina/Planner.store") }

    init() throws {
        let calendar = try calendar(in: "Africa/Cairo")
        zone = calendar.timeZone
        time = TestTime(CivilDay(id: "2027-01-15").date(atMinute: 720, in: calendar))
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test func aSessionBelongsToTheDayItStartedIn() throws {
        let fajr = try #require(scheduler.times(onDayOf: time.date).times[.fajr])
        time.date = fajr.addingTimeInterval(-600)
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.stopwatch, taskName: nil)
        run(tracker, minutes: 15)
        #expect(tracker.focusSeconds(on: yesterday) == 900)
        #expect(tracker.focusSeconds(on: today) == 0)

        let reopened = self.tracker(on: PlannerStore(url: url))
        _ = reopened.restore()
        reopened.resume()
        run(reopened, minutes: 10)
        reopened.end()
        #expect(PlannerStore(url: url).focusSeconds(on: yesterday) == 900)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 600)
    }

    @Test(arguments: [
        (.stopwatch, nil), (.pomodoro(FocusLengths()), .focus), (.timer(minutes: 25), .timer),
    ] as [(FocusSession.Mode, FocusSession.Ending?)])
    func aSessionResumedOnALaterDayCountsForThatDay(mode: FocusSession.Mode, ending: FocusSession.Ending?) throws {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(mode, taskName: "Report")
        run(tracker, minutes: 10)
        time.pass(30.5)
        tracker.pause()
        time.pass(64_800)
        let paused = try #require(tracker.session)
        let resumedAt = time.date

        tracker.resume()
        let resumed = try #require(tracker.session)
        #expect(!resumed.isPaused)
        #expect(resumed.elapsed(at: time.now) == 630.5)
        #expect(resumed.remaining(at: time.now) == paused.remaining(at: time.now))
        #expect(resumed.phase == paused.phase)
        #expect(resumed.round == paused.round)
        #expect(resumed.stretch(at: time.now)?.id != paused.stretch(at: time.now)?.id)
        #expect(resumed.stretch(at: time.now)?.startedAt == resumedAt)
        #expect(resumed.stretch(at: time.now)?.taskName == "Report")
        #expect(tracker.focusSeconds(on: today) == 630)
        #expect(tracker.focusSeconds(on: tomorrow) == 0)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 630)
        #expect(PlannerStore(url: url).savedSession?.day == tomorrow.id)
        #expect(PlannerStore(url: url).savedSession?.session == resumed)

        run(tracker, minutes: 14)
        time.pass(29.5)
        let events = tracker.advance()
        #expect(events.map(\.ending) == (ending.map { [$0] } ?? []))
        #expect(events.allSatisfy { $0.stretch?.seconds == 870 && $0.stretch?.startedAt == resumedAt })
        #expect(tracker.focusSeconds(on: today) == 630)
        #expect(tracker.focusSeconds(on: tomorrow) == 870)
        tracker.end()
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 630)
        #expect(PlannerStore(url: url).focusSeconds(on: tomorrow) == 870)
    }

    @Test func everyLaterDayOfASessionCountsOnce() {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.stopwatch, taskName: nil)
        run(first, minutes: 10)
        first.quit()
        time.pass(86_400)

        let second = tracker(on: PlannerStore(url: url))
        _ = second.restore()
        second.resume()
        run(second, minutes: 5)
        second.pause()
        second.resume()
        run(second, minutes: 2)
        #expect(second.focusSeconds(on: today) == 600)
        #expect(second.focusSeconds(on: tomorrow) == 420)
        time.pass(86_400)
        time.awakeTime = 5

        let third = tracker(on: PlannerStore(url: url))
        _ = third.restore()
        #expect(third.focusSeconds(on: today) == 600)
        #expect(third.focusSeconds(on: tomorrow) == 420)
        third.resume()
        #expect(third.session?.elapsed(at: time.now) == 1020)
        run(third, minutes: 3)
        third.end()
        let store = PlannerStore(url: url)
        #expect([today, tomorrow, tomorrow.adding(1)].map(store.focusSeconds) == [600, 420, 180])
    }

    @Test func aSessionResumedOnTheSameDayKeepsItsStretch() {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.stopwatch, taskName: nil)
        let stretch = tracker.session?.stretch(at: time.now)
        run(tracker, minutes: 10)
        tracker.pause()
        time.pass(3600)
        tracker.resume()
        run(tracker, minutes: 5)
        #expect(tracker.session?.stretch(at: time.now)?.id == stretch?.id)
        #expect(tracker.session?.stretch(at: time.now)?.seconds == 900)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 900)
    }

    @Test func aTimerThatNeverPausedStaysOnItsDay() throws {
        let fajr = try #require(scheduler.times(onDayOf: time.date).times[.fajr])
        time.date = fajr.addingTimeInterval(-600)
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.timer(minutes: 25), taskName: nil)
        run(tracker, minutes: 15)
        tracker.resume()
        #expect(run(tracker, minutes: 10).map(\.stretch?.seconds) == [1500])
        #expect(PlannerStore(url: url).focusSeconds(on: yesterday) == 1500)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 0)
    }

    @Test func aBreakResumedOnALaterDayLeavesTheFocusWhereItWas() {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        time.pass(1560)
        tracker.pause()
        time.pass(86_400)
        #expect(tracker.focusSeconds(on: tomorrow) == 0)
        tracker.resume()
        #expect(tracker.session?.phase == .shortBreak)
        #expect(tracker.session?.remaining(at: time.now) == 240)
        run(tracker, minutes: 4)
        #expect(tracker.focusSeconds(on: today) == 1500)
        #expect(tracker.focusSeconds(on: tomorrow) == 0)
        tracker.startNextFocus()
        run(tracker, minutes: 25)
        #expect(tracker.focusSeconds(on: today) == 1500)
        #expect(tracker.focusSeconds(on: tomorrow) == 1500)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 1500)
        #expect(PlannerStore(url: url).focusSeconds(on: tomorrow) == 1500)
    }

    @Test func aFocusAfterAResumedOneCountsWhole() {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        run(tracker, minutes: 10)
        tracker.pause()
        time.pass(86_400)
        tracker.resume()
        run(tracker, minutes: 20)
        tracker.startNextFocus()
        run(tracker, minutes: 10)
        #expect(tracker.focusSeconds(on: tomorrow) == 1500)
        run(tracker, minutes: 15)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 600)
        #expect(PlannerStore(url: url).focusSeconds(on: tomorrow) == 2400)
    }

    @Test func eachFocusOfAPomodoroChoosesItsOwnDay() throws {
        let fajr = try #require(scheduler.times(onDayOf: time.date).times[.fajr])
        time.date = fajr.addingTimeInterval(-600)
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        run(tracker, minutes: 30)
        tracker.startNextFocus()
        run(tracker, minutes: 10)
        #expect(tracker.focusSeconds(on: yesterday) == 1500)
        #expect(tracker.focusSeconds(on: today) == 600)
        tracker.end()
        #expect(PlannerStore(url: url).focusSeconds(on: yesterday) == 1500)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 600)
    }

    @Test(arguments: [true, false])
    func anEndNobodyNoticedIsKeptOnItsOwnDay(isNewSession: Bool) throws {
        let fajr = try #require(scheduler.times(onDayOf: time.date).times[.fajr])
        time.date = fajr.addingTimeInterval(-600)
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        time.pass(1800)
        if isNewSession {
            tracker.start(.stopwatch, taskName: nil)
        } else {
            tracker.startNextFocus()
        }
        #expect(tracker.session?.phase == .focus)
        #expect(PlannerStore(url: url).focusSeconds(on: yesterday) == 1500)
        #expect(PlannerStore(url: url).savedSession?.day == today.id)
        run(tracker, minutes: 2)
        #expect(tracker.focusSeconds(on: yesterday) == 1500)
        #expect(tracker.focusSeconds(on: today) == 120)
    }

    @Test(arguments: [(59.0, 0), (60, 60)])
    func lessThanAMinuteIsNotKept(seconds: TimeInterval, kept: Int) {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.stopwatch, taskName: nil)
        time.pass(seconds)
        tracker.end()
        #expect(tracker.session == nil)
        #expect(tracker.focusSeconds(on: today) == kept)
        let store = PlannerStore(url: url)
        #expect(store.focusSeconds(on: today) == kept)
        #expect(store.savedSession == nil)
    }

    @Test(arguments: [true, false])
    func aCrashLosesAtMostAMinute(isRestarted: Bool) {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.stopwatch, taskName: "Report")
        run(first, minutes: 10.5)
        #expect(first.focusSeconds(on: today) == 630)

        time.pass(7200)
        if isRestarted { time.awakeTime = 5 }
        let store = PlannerStore(url: url)
        let second = tracker(on: store)
        #expect(second.restore().isEmpty)
        #expect(second.session?.isPaused == true)
        #expect(second.session?.taskName == "Report")
        #expect(second.focusSeconds(on: today) == 600)
        #expect(store.focusSeconds(on: today) == 600)
        #expect(PlannerStore(url: url).savedSession?.session.isPaused == true)

        second.resume()
        run(second, minutes: 2)
        second.end()
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 720)
    }

    @Test func aCrashInTheThirdFocusKeepsTheEarlierOnes() {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.pomodoro(FocusLengths()), taskName: nil)
        run(first, minutes: 30)
        first.startNextFocus()
        run(first, minutes: 30)
        first.startNextFocus()
        run(first, minutes: 10.5)
        time.pass(7200)
        time.awakeTime = 5

        let second = tracker(on: PlannerStore(url: url))
        #expect(second.restore().isEmpty)
        #expect(second.session?.round == 3)
        #expect(second.session?.phase == .focus)
        #expect(second.session?.isPaused == true)
        #expect(second.focusSeconds(on: today) == 3600)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 3600)

        second.resume()
        #expect(run(second, minutes: 15).map(\.ending) == [.focus])
        #expect(second.session?.phase == .shortBreak)
        #expect(second.focusSeconds(on: today) == 4500)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 4500)
    }

    @Test(arguments: [FocusSession.Mode.timer(minutes: 25), .pomodoro(FocusLengths())])
    func aClockMovedBackWhileClosedChangesNothing(mode: FocusSession.Mode) {
        let first = tracker(on: PlannerStore(url: url))
        first.start(mode, taskName: nil)
        run(first, minutes: 10)
        time.date -= 86_400
        time.awakeTime = 5

        let second = tracker(on: PlannerStore(url: url))
        #expect(second.restore().isEmpty)
        #expect(second.session?.remaining(at: time.now) == 900)
        #expect(second.focusSeconds(on: today) == 600)
        #expect(second.focusSeconds(on: yesterday) == 0)

        second.resume()
        #expect(run(second, minutes: 15).count == 1)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 1500)
        #expect(PlannerStore(url: url).focusSeconds(on: yesterday) == 0)
    }

    @Test func aSavedSessionThatCannotBeReadIsDropped() throws {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.stopwatch, taskName: nil)
        run(first, minutes: 5)
        try runSQL("UPDATE ZFOCUSSTATERECORD SET ZDATA = X'00'", on: url)

        let store = PlannerStore(url: url)
        let second = tracker(on: store)
        #expect(second.restore().isEmpty)
        #expect(second.session == nil)
        #expect(second.focusSeconds(on: today) == 300)
        #expect(store.isSaving)

        second.start(.stopwatch, taskName: nil)
        run(second, minutes: 1)
        #expect(store.isSaving)
        #expect(second.focusSeconds(on: today) == 360)
        #expect(PlannerStore(url: url).savedSession?.session == second.session)
    }

    @Test func quittingLosesNothing() {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.pomodoro(FocusLengths()), taskName: "Report")
        run(first, minutes: 10.5)
        first.quit()
        time.pass(3600)

        let second = tracker(on: PlannerStore(url: url))
        #expect(second.restore().isEmpty)
        #expect(second.session?.isPaused == true)
        #expect(second.session?.remaining(at: time.now) == 870)
        #expect(second.focusSeconds(on: today) == 630)
        #expect(second.restore().isEmpty)
        #expect(second.focusSeconds(on: today) == 630)
    }

    @Test(arguments: [(9.0, true), (11, true), (9, false), (11, false)])
    func aTimerThatEndedWhileClosedIsReported(minutesAgo: Double, isRestarted: Bool) throws {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.timer(minutes: 25), taskName: "Report")
        let end = time.date.addingTimeInterval(1500)
        run(first, minutes: 10)
        first.quit()
        time.pass((15 + minutesAgo) * 60)
        if isRestarted { time.awakeTime = 5 }

        let second = tracker(on: PlannerStore(url: url))
        let events = second.restore()
        #expect(events.map(\.ending) == (minutesAgo == 9 ? [.timer] : []))
        #expect(events.allSatisfy { $0.at == end && $0.stretch?.seconds == 600 })
        #expect(second.session == nil)
        #expect(second.canStartFocus)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 600)
        #expect(PlannerStore(url: url).savedSession == nil)
    }

    @Test(arguments: [9.0, 11])
    func aTimerThatEndedLongAgoInSleepIsQuiet(minutesAgo: Double) {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.timer(minutes: 25), taskName: nil)
        run(tracker, minutes: 10)
        tracker.sleep()
        time.date += (15 + minutesAgo) * 60
        #expect(tracker.advance().map(\.ending) == (minutesAgo == 9 ? [.timer] : []))
        #expect(tracker.session == nil)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 600)
        #expect(PlannerStore(url: url).savedSession == nil)
    }

    @Test(arguments: [true, false])
    func anEndJustBeforeQuittingIsStillReported(isTimer: Bool) {
        let first = tracker(on: PlannerStore(url: url))
        first.start(isTimer ? .timer(minutes: 25) : .pomodoro(FocusLengths()), taskName: nil)
        time.pass(1501)
        first.quit()
        #expect(first.nextWake == 0)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 1500)

        time.pass(60)
        let second = tracker(on: PlannerStore(url: url))
        #expect(second.restore().map(\.ending) == [isTimer ? .timer : .focus])
        #expect(second.focusSeconds(on: today) == 1500)
        #expect(second.nextWake == nil)
        #expect(second.advance().isEmpty)
    }

    @Test(arguments: [true, false])
    func aTimerStillRunningAfterALaunchGoesOn(hasQuit: Bool) {
        let first = tracker(on: PlannerStore(url: url))
        first.start(.timer(minutes: 25), taskName: nil)
        run(first, minutes: 10)
        if hasQuit { first.quit() }
        time.pass(300)

        let second = tracker(on: PlannerStore(url: url))
        #expect(second.restore().isEmpty)
        #expect(second.session?.isPaused == false)
        #expect(second.session?.remaining(at: time.now) == 600)
        #expect(second.focusSeconds(on: today) == 600)
        #expect(run(second, minutes: 10).map(\.ending) == [.timer])
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 1200)
    }

    @Test func breaksAreNotCounted() {
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        #expect(run(tracker, minutes: 28).map(\.ending) == [.focus])
        #expect(tracker.session?.phase == .shortBreak)
        #expect(tracker.focusSeconds(on: today) == 1500)
        #expect(store.focusSeconds(on: today) == 1500)
        #expect(run(tracker, minutes: 30).map(\.ending) == [.shortBreak])
        #expect(tracker.session?.phase == .waiting)
        #expect(tracker.focusSeconds(on: today) == 1500)
        tracker.end()
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 1500)
    }

    @Test func endingEarlyKeepsWhatWasDone() {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        run(tracker, minutes: 7.5)
        tracker.pause()
        time.pass(600)
        tracker.end()
        #expect(tracker.session == nil)
        #expect(tracker.focusSeconds(on: today) == 450)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 450)
        #expect(PlannerStore(url: url).savedSession == nil)
    }

    @Test func todayIncludesTheRunningSession() {
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.timer(minutes: 5), taskName: nil)
        run(tracker, minutes: 5)
        tracker.start(.stopwatch, taskName: nil)
        time.pass(30)
        #expect(tracker.focusSeconds(on: today) == 330)
        run(tracker, minutes: 2)
        #expect(tracker.focusSeconds(on: today) == 450)
        #expect(tracker.focusSeconds(on: yesterday) == 0)
        #expect(store.focusSeconds(on: today) == 420)
    }

    @Test func aWaitingPomodoroGivesWayToANewOne() {
        let tracker = tracker(on: PlannerStore(url: url))
        #expect(tracker.canStartFocus)
        tracker.start(.pomodoro(FocusLengths()), taskName: "First")
        #expect(!tracker.canStartFocus)
        tracker.start(.stopwatch, taskName: "Second")
        #expect(tracker.session?.taskName == "First")
        tracker.pause()
        #expect(!tracker.canStartFocus)
        tracker.start(.stopwatch, taskName: "Second")
        #expect(tracker.session?.taskName == "First")
        tracker.resume()
        run(tracker, minutes: 26)
        #expect(!tracker.canStartFocus)
        run(tracker, minutes: 4)
        #expect(tracker.canStartFocus)
        tracker.start(.pomodoro(FocusLengths()), taskName: "Second")
        #expect(tracker.session?.taskName == "Second")
        #expect(tracker.session?.round == 1)
        #expect(tracker.focusSeconds(on: today) == 1500)
    }

    @Test func theNextWakeIsTheNextMinuteOrTheEnd() {
        let tracker = tracker(on: PlannerStore(url: url))
        tracker.start(.timer(minutes: 2), taskName: nil)
        #expect(tracker.nextWake == 60)
        time.pass(45)
        #expect(tracker.nextWake == 15)
        tracker.sleep()
        time.date += 60
        #expect(tracker.advance().isEmpty)
        #expect(tracker.nextWake == 15)
        time.pass(15)
        #expect(tracker.advance().map(\.ending) == [.timer])
        #expect(tracker.nextWake == nil)
    }

    @Test func withoutASessionThereIsNoNextWake() {
        let tracker = tracker(on: PlannerStore(url: url))
        #expect(tracker.nextWake == nil)
        #expect(tracker.restore().isEmpty)
        #expect(tracker.advance().isEmpty)
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        #expect(tracker.nextWake == 60)
        tracker.pause()
        #expect(tracker.nextWake == nil)
        tracker.resume()
        run(tracker, minutes: 30)
        #expect(tracker.session?.phase == .waiting)
        #expect(tracker.nextWake == nil)
        tracker.end()
        #expect(tracker.nextWake == nil)
    }

    @Test func aFailedSaveIsRepeatedWithTheNextOne() throws {
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.timer(minutes: 5), taskName: nil)
        run(tracker, minutes: 4)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        #expect(run(tracker, minutes: 1).map(\.ending) == [.timer])
        #expect(!store.isSaving)
        #expect(tracker.focusSeconds(on: today) == 300)
        #expect(store.savedSession == nil)

        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 240)
        store.save(PlannedTask(
            id: UUID(), name: "Call", day: CivilDay(id: today.id), startMinute: 600, minutes: 15, isDone: false
        ))
        #expect(store.isSaving)
        let reopened = PlannerStore(url: url)
        #expect(reopened.focusSeconds(on: today) == 300)
        #expect(reopened.savedSession == nil)
    }

    @Test func quittingRepeatsAFailedSaveWithoutASession() throws {
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.stopwatch, taskName: nil)
        run(tracker, minutes: 4)
        time.pass(30)
        try runSQL("ALTER TABLE ATRANSACTION RENAME TO AHIDDEN", on: url)
        tracker.end()
        #expect(!store.isSaving)
        try runSQL("ALTER TABLE AHIDDEN RENAME TO ATRANSACTION", on: url)
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 240)

        tracker.quit()
        #expect(store.isSaving)
        let reopened = PlannerStore(url: url)
        #expect(reopened.focusSeconds(on: today) == 270)
        #expect(reopened.savedSession == nil)
        #expect(!isNotified { store.isSaving } when: { tracker.quit() })
    }

    @Test func aStretchAndItsSessionAreSavedTogetherOrNotAtAll() throws {
        let store = PlannerStore(url: url)
        let tracker = tracker(on: store)
        tracker.start(.pomodoro(FocusLengths()), taskName: nil)
        run(tracker, minutes: 24)
        try runSQL("ALTER TABLE ZFOCUSSTATERECORD RENAME TO ZHIDDEN", on: url)
        #expect(run(tracker, minutes: 1).map(\.ending) == [.focus])
        #expect(!store.isSaving)
        try runSQL("ALTER TABLE ZHIDDEN RENAME TO ZFOCUSSTATERECORD", on: url)

        let reopened = self.tracker(on: PlannerStore(url: url))
        _ = reopened.restore()
        #expect(reopened.session?.phase == .focus)
        reopened.resume()
        #expect(run(reopened, minutes: 1).map(\.ending) == [.focus])
        #expect(PlannerStore(url: url).focusSeconds(on: today) == 1500)
    }

    private func tracker(on store: PlannerStore) -> FocusTracker {
        let clock = WorshipClock(scheduler: scheduler, timeZone: zone)
        let time = time
        return FocusTracker(store: store, clock: { clock }, now: { time.now })
    }

    @discardableResult
    private func run(_ tracker: FocusTracker, minutes: Double) -> [FocusSession.Event] {
        var left = minutes * 60
        var events: [FocusSession.Event] = []
        while let wake = tracker.nextWake, wake <= left {
            time.pass(wake)
            left -= wake
            events += tracker.advance()
        }
        time.pass(left)
        return events
    }
}

private final class TestTime {
    var date: Date
    var awakeTime: TimeInterval = 1_000

    init(_ date: Date) {
        self.date = date
    }

    var now: NotchMoment { NotchMoment(date: date, awakeTime: awakeTime) }

    func pass(_ seconds: TimeInterval) {
        date += seconds
        awakeTime += seconds
    }
}
