import Foundation
import SakinaKit
import Testing

struct FocusSessionTests {
    private func at(_ minutes: Double, slept: Double = 0, clockMoved: Double = 0) -> NotchMoment {
        NotchMoment(
            date: date(minutes + clockMoved),
            awakeTime: 1_000 + (minutes - slept) * 60
        )
    }

    private func date(_ minutes: Double) -> Date {
        Date(timeIntervalSinceReferenceDate: 800_000_000 + minutes * 60)
    }

    private func pomodoro(_ lengths: FocusLengths = FocusLengths()) -> FocusSession {
        FocusSession(.pomodoro(lengths), taskName: "Report", at: at(0))
    }

    private func reopened(_ session: FocusSession) throws -> FocusSession {
        try JSONDecoder().decode(FocusSession.self, from: JSONEncoder().encode(session))
    }

    @Test func fourRoundsThenALongBreak() {
        var session = pomodoro()
        var start = 0.0
        var stretches: Set<UUID> = []
        for round in 1...4 {
            #expect(session.phase == .focus)
            #expect(session.round == round)
            let focus = session.advance(to: at(start + 25))
            #expect(focus.map(\.ending) == [.focus])
            #expect(focus.first?.stretch?.seconds == 1500)
            #expect(focus.first?.stretch?.startedAt == date(start))
            stretches.formUnion(focus.compactMap(\.stretch?.id))

            let isLast = round == 4
            #expect(session.phase == (isLast ? .longBreak : .shortBreak))
            #expect(session.round == round)
            start += isLast ? 40 : 30
            let rest = session.advance(to: at(start))
            #expect(rest == [.init(ending: isLast ? .longBreak : .shortBreak, at: date(start), stretch: nil)])
            #expect(session.phase == .waiting)

            start += 7
            #expect(session.advance(to: at(start)).isEmpty)
            if !isLast { session.startNextFocus(at: at(start)) }
        }
        #expect(session.round == 1)
        #expect(stretches.count == 4)
        #expect(!session.isOver)
    }

    @Test func aBreakStartsByItselfAndFocusWaits() {
        var session = pomodoro()
        _ = session.advance(to: at(25))
        #expect(session.phase == .shortBreak)
        #expect(session.remaining(at: at(26)) == 240)
        #expect(session.elapsed(at: at(26)) == 60)
        #expect(session.nextChange(at: at(26)) == 240)
        #expect(session.stretch(at: at(26)) == nil)

        _ = session.advance(to: at(30))
        #expect(session.phase == .waiting)
        #expect(session.remaining(at: at(90)) == nil)
        #expect(session.nextChange(at: at(90)) == nil)
        #expect(session.stretch(at: at(90)) == nil)
        #expect(session.elapsed(at: at(90)) == 0)
        #expect(!session.isPaused)

        session.startNextFocus(at: at(90))
        #expect(session.phase == .focus)
        #expect(session.round == 2)
        #expect(session.remaining(at: at(91)) == 1440)
        #expect(session.stretch(at: at(91))?.startedAt == date(90))
        #expect(session.stretch(at: at(91))?.taskName == "Report")
    }

    @Test func everyPhaseKnowsItsLengthAndWhetherItRuns() {
        var session = pomodoro(FocusLengths(focus: 50, shortBreak: 10, longBreak: 20))
        #expect(session.phaseLength == 3000)
        _ = session.advance(to: at(51))
        #expect(session.phaseLength == 600)
        #expect(session.isRunning)
        session.pause(at: at(52))
        #expect(!session.isRunning)
        session.resume(at: at(52))
        _ = session.advance(to: at(60))
        #expect(session.phaseLength == nil)
        #expect(!session.isRunning)
        #expect(FocusSession(.timer(minutes: 180), at: at(0)).phaseLength == 10_800)
        #expect(FocusSession(.stopwatch, at: at(0)).phaseLength == nil)
    }

    @Test func aLateWakeUpStillEndsAtTheRightMoment() {
        var session = pomodoro()
        let events = session.advance(to: at(25.05))
        #expect(events.map(\.ending) == [.focus])
        #expect(events.first?.at == date(25))
        #expect(events.first?.stretch?.seconds == 1500)
        #expect(session.remaining(at: at(25.05)) == 297)
    }

    @Test func aLongGapReportsEveryEndInOrder() {
        var session = pomodoro()
        let events = session.advance(to: at(50))
        #expect(events.map(\.ending) == [.focus, .shortBreak])
        #expect(events.map(\.at) == [date(25), date(30)])
        #expect(events.map(\.stretch?.seconds) == [1500, nil])
        #expect(session.phase == .waiting)
        #expect(session.round == 2)
    }

    @Test func pausesDoNotCount() {
        for mode in [FocusSession.Mode.pomodoro(FocusLengths()), .timer(minutes: 25)] {
            var session = FocusSession(mode, at: at(0))
            session.pause(at: at(10))
            #expect(session.isPaused)
            #expect(session.advance(to: at(17)).isEmpty)
            #expect(session.remaining(at: at(17)) == 900)
            #expect(session.elapsed(at: at(17)) == 600)
            #expect(session.stretch(at: at(17))?.seconds == 600)
            #expect(session.nextChange(at: at(17)) == nil)
            session.resume(at: at(17))
            #expect(!session.isPaused)
            #expect(session.nextChange(at: at(17)) == 900)
            let events = session.advance(to: at(32))
            #expect(events.map(\.at) == [date(32)])
            #expect(events.first?.stretch?.seconds == 1500)
        }
    }

    @Test func aPomodoroPausesForSleep() {
        var session = pomodoro()
        session.sleep(at: at(10))
        #expect(session.advance(to: at(70, slept: 60)).isEmpty)
        #expect(session.isPaused)
        #expect(session.remaining(at: at(75, slept: 60)) == 900)
        #expect(session.stretch(at: at(75, slept: 60))?.seconds == 600)
    }

    @Test func aBreakPausesForSleep() {
        var session = pomodoro()
        _ = session.advance(to: at(25))
        session.sleep(at: at(27))
        #expect(session.advance(to: at(87, slept: 60)).isEmpty)
        #expect(session.isPaused)
        #expect(session.phase == .shortBreak)
        session.resume(at: at(90, slept: 60))
        #expect(session.advance(to: at(93, slept: 60)).map(\.at) == [date(93)])
    }

    @Test func aStopwatchPausesForSleep() {
        var session = FocusSession(.stopwatch, at: at(0))
        session.sleep(at: at(10))
        #expect(session.advance(to: at(70, slept: 59)).isEmpty)
        #expect(session.isPaused)
        #expect(session.elapsed(at: at(75, slept: 59)) == 600)
        session.resume(at: at(75, slept: 59))
        #expect(session.stretch(at: at(76, slept: 59))?.seconds == 660)
    }

    @Test(arguments: [true, false])
    func aTimerFollowsTheClockThroughSleep(isTold: Bool) {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        if isTold { session.sleep(at: at(10)) }
        #expect(session.advance(to: at(20, slept: 10)).isEmpty)
        #expect(!session.isPaused)
        #expect(session.remaining(at: at(20, slept: 10)) == 300)
        #expect(session.elapsed(at: at(20, slept: 10)) == 600)
        let events = session.advance(to: at(25.05, slept: 10))
        #expect(events.map(\.ending) == [.timer])
        #expect(events.first?.at == date(25))
        #expect(events.first?.stretch?.seconds == 900)
        #expect(session.isOver)
    }

    @Test(arguments: [true, false])
    func aTimerThatEndedDuringSleepReportsWhen(isTold: Bool) {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        if isTold { session.sleep(at: at(10)) }
        let events = session.advance(to: at(60, slept: 50))
        #expect(events.map(\.at) == [date(25)])
        #expect(events.first?.stretch?.seconds == 600)
        #expect(session.isOver)
        #expect(session.remaining(at: at(60, slept: 50)) == 0)
        #expect(session.nextChange(at: at(60, slept: 50)) == nil)
        #expect(session.stretch(at: at(60, slept: 50)) == nil)
        #expect(session.advance(to: at(61, slept: 50)).isEmpty)
    }

    @Test func aPausedTimerDoesNotRunDuringSleep() {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        session.pause(at: at(15))
        session.sleep(at: at(16))
        #expect(session.advance(to: at(76, slept: 60)).isEmpty)
        #expect(session.isPaused)
        #expect(session.remaining(at: at(76, slept: 60)) == 600)
        session.resume(at: at(76, slept: 60))
        #expect(session.advance(to: at(86, slept: 60)).map(\.at) == [date(86)])
    }

    @Test func aTimerPausedAfterSleepKeepsBothCounts() {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        session.sleep(at: at(10))
        _ = session.advance(to: at(20, slept: 10))
        session.pause(at: at(21, slept: 10))
        #expect(session.remaining(at: at(30, slept: 10)) == 240)
        #expect(session.stretch(at: at(30, slept: 10))?.seconds == 660)
    }

    @Test func anEndJustBeforeSleepOrPauseIsStillReported() throws {
        let changes: [(inout FocusSession, NotchMoment) -> Void] = [{ $0.sleep(at: $1) }, { $0.pause(at: $1) }]
        for change in changes {
            var session = pomodoro()
            change(&session, at(25.05))
            #expect(session.phase == .shortBreak)
            #expect(session.isPaused)
            session = try reopened(session)
            let events = session.advance(to: at(85, slept: 59))
            #expect(events.map(\.ending) == [.focus])
            #expect(events.first?.at == date(25))
            #expect(events.first?.stretch?.seconds == 1500)
            #expect(session.remaining(at: at(85, slept: 59)) == 297)
            #expect(session.advance(to: at(86, slept: 59)).isEmpty)

            var timer = FocusSession(.timer(minutes: 25), at: at(0))
            change(&timer, at(25.05))
            #expect(!timer.isPaused)
            #expect(timer.advance(to: at(85, slept: 59)).map(\.at) == [date(25)])
        }
    }

    @Test func changingTheClockKeepsTheTimeLeft() {
        for moved in [60.0, -60.0] {
            var session = pomodoro()
            var stopwatch = FocusSession(.stopwatch, at: at(0))
            #expect(session.advance(to: at(10, clockMoved: moved)).isEmpty)
            #expect(session.remaining(at: at(10, clockMoved: moved)) == 900)
            #expect(session.stretch(at: at(10, clockMoved: moved))?.seconds == 600)
            #expect(session.advance(to: at(25, clockMoved: moved)).map(\.at) == [date(25 + moved)])
            #expect(stopwatch.advance(to: at(10, clockMoved: moved)).isEmpty)
            #expect(stopwatch.elapsed(at: at(10, clockMoved: moved)) == 600)
            #expect(stopwatch.stretch(at: at(10, clockMoved: moved))?.seconds == 600)
        }
    }

    @Test(arguments: [true, false])
    func aClockMovedBackDoesNotStretchATimer(isAdvancedEveryMinute: Bool) {
        for late in [0, 0.05] {
            var session = FocusSession(.timer(minutes: 25), at: at(0))
            if isAdvancedEveryMinute {
                for minute in 1..<25 {
                    let now = at(Double(minute), clockMoved: minute < 10 ? 0 : -60)
                    #expect(session.advance(to: now).isEmpty)
                }
            }
            #expect(session.remaining(at: at(24, clockMoved: -60)) == 60)
            #expect(session.nextChange(at: at(24, clockMoved: -60)) == 60)
            let events = session.advance(to: at(25 + late, clockMoved: -60))
            #expect(events.map(\.ending) == [.timer])
            #expect(events.first?.at == date(-35))
            #expect(events.first?.stretch?.seconds == 1500)
            #expect(session.isOver)
        }
    }

    @Test(arguments: [true, false])
    func aClockMovedBackAfterSleepCountsTheSame(isAdvancedEveryMinute: Bool) {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        session.sleep(at: at(10))
        _ = session.advance(to: at(20, slept: 10))
        if isAdvancedEveryMinute {
            for minute in 21..<28 {
                #expect(session.advance(to: at(Double(minute), slept: 10, clockMoved: -3)).isEmpty)
            }
        }
        let events = session.advance(to: at(28, slept: 10, clockMoved: -3))
        #expect(events.map(\.at) == [date(25)])
        #expect(events.first?.stretch?.seconds == 1080)
    }

    @Test func aTimerPausedAfterTheClockMovedBackKeepsItsLength() {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        session.pause(at: at(15, clockMoved: -60))
        #expect(session.remaining(at: at(20, clockMoved: -60)) == 600)
        session.resume(at: at(20, clockMoved: -60))
        #expect(session.advance(to: at(30, clockMoved: -60)).map(\.at) == [date(-30)])
    }

    @Test func aPauseOrSleepSettlesATimerThatCountedItsLength() {
        let changes: [(inout FocusSession, NotchMoment) -> Void] = [{ $0.sleep(at: $1) }, { $0.pause(at: $1) }]
        for change in changes {
            var session = FocusSession(.timer(minutes: 25), at: at(0))
            change(&session, at(25.05, clockMoved: -60))
            #expect(session.isOver)
            let events = session.advance(to: at(85, slept: 59, clockMoved: -60))
            #expect(events.map(\.at) == [date(-35)])
            #expect(events.first?.stretch?.seconds == 1500)
        }
    }

    @Test(arguments: [true, false])
    func aClockMovedForwardEndsATimerAtOnce(isAdvancedEveryMinute: Bool) {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        if isAdvancedEveryMinute {
            for minute in 1...10 { #expect(session.advance(to: at(Double(minute))).isEmpty) }
        }
        let events = session.advance(to: at(10, clockMoved: 60))
        #expect(events.map(\.at) == [date(25)])
        #expect(events.first?.stretch?.seconds == 600)
        #expect(session.isOver)
    }

    @Test func newLengthsWaitForTheNextSession() {
        var lengths = FocusLengths(focus: 50, shortBreak: 10, longBreak: 20)
        var session = pomodoro(lengths)
        lengths.focus = 1
        lengths.shortBreak = 1
        #expect(session.remaining(at: at(0)) == 3000)
        _ = session.advance(to: at(50))
        #expect(session.remaining(at: at(50)) == 600)
        #expect(session.mode == .pomodoro(FocusLengths(focus: 50, shortBreak: 10, longBreak: 20)))
    }

    @Test func aStopwatchHasNoEnd() {
        var session = FocusSession(.stopwatch, at: at(0))
        #expect(session.advance(to: at(600)).isEmpty)
        #expect(session.remaining(at: at(600)) == nil)
        #expect(session.nextChange(at: at(600)) == nil)
        #expect(session.elapsed(at: at(601)) == 36_060)
        #expect(session.stretch(at: at(601))?.seconds == 36_060)
        #expect(!session.isOver)
    }

    @Test(arguments: [5.0, 100_000.0])
    func aRestoredSessionNeverCountsTheTimeBefore(awakeTime: TimeInterval) throws {
        func restored(_ minutes: Double) -> NotchMoment {
            NotchMoment(date: date(20 + minutes), awakeTime: awakeTime + minutes * 60)
        }
        for mode in [FocusSession.Mode.pomodoro(FocusLengths()), .stopwatch, .timer(minutes: 25)] {
            var running = FocusSession(mode, at: at(0))
            _ = running.advance(to: at(9))
            let id = running.stretch(at: at(9))?.id
            var session = try reopened(running)
            #expect(session == running)
            session.sleep(at: at(10))
            #expect(session.advance(to: restored(0)).isEmpty)
            #expect(session.stretch(at: restored(0))?.id == id)
            #expect(session.stretch(at: restored(0))?.seconds == 600)

            if case .timer = mode {
                #expect(!session.isPaused)
                #expect(session.remaining(at: restored(0)) == 300)
                #expect(session.advance(to: restored(5)).first?.stretch?.seconds == 900)
            } else {
                #expect(session.isPaused)
                #expect(session.stretch(at: restored(3))?.seconds == 600)
                session.resume(at: restored(3))
                #expect(session.stretch(at: restored(4))?.seconds == 660)
            }
        }
    }

    @Test(arguments: [5.0, 100_000.0])
    func aRestoredTimerThatEndedWhileClosedReportsWhen(awakeTime: TimeInterval) throws {
        var session = try reopened(FocusSession(.timer(minutes: 25), at: at(0)))
        session.sleep(at: at(10))
        let events = session.advance(to: NotchMoment(date: date(34), awakeTime: awakeTime))
        #expect(events.map(\.at) == [date(25)])
        #expect(events.first?.stretch?.seconds == 600)
        #expect(session.isOver)
    }

    @Test(arguments: [5.0, 100_000.0])
    func aRestoredPausedTimerStaysPaused(awakeTime: TimeInterval) throws {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        session.pause(at: at(10))
        session = try reopened(session)
        session.sleep(at: at(11))
        let opened = NotchMoment(date: date(90), awakeTime: awakeTime)
        #expect(session.advance(to: opened).isEmpty)
        #expect(session.isPaused)
        #expect(session.remaining(at: opened) == 900)
        #expect(session.stretch(at: opened)?.seconds == 600)
        session.resume(at: opened)
        let events = session.advance(to: NotchMoment(date: date(105), awakeTime: awakeTime + 900))
        #expect(events.map(\.at) == [date(105)])
        #expect(events.first?.stretch?.seconds == 1500)
    }

    @Test(arguments: [5.0, 100_000.0])
    func aRestoredBreakWaitsPaused(awakeTime: TimeInterval) throws {
        var session = pomodoro()
        _ = session.advance(to: at(26))
        session = try reopened(session)
        session.sleep(at: at(27))
        let opened = NotchMoment(date: date(90), awakeTime: awakeTime)
        #expect(session.advance(to: opened).isEmpty)
        #expect(session.phase == .shortBreak)
        #expect(session.isPaused)
        #expect(session.remaining(at: opened) == 180)
        #expect(session.stretch(at: opened) == nil)
        session.resume(at: opened)
        let events = session.advance(to: NotchMoment(date: date(93), awakeTime: awakeTime + 180))
        #expect(events == [.init(ending: .shortBreak, at: date(93), stretch: nil)])
    }

    @Test(arguments: [
        (.focus, ["shortBreak", "longBreak"]),
        (.shortBreak, ["waiting"]),
        (.longBreak, ["waiting"]),
        (.timer, ["none", "over"]),
    ] as [(FocusSession.Ending, Set<String>)])
    func anEndIsNewsOnlyRightAfterIt(ending: FocusSession.Ending, expected: Set<String>) {
        var sessions: [String: FocusSession?] = ["none": FocusSession?.none, "focus": pomodoro()]
        var session = pomodoro()
        _ = session.advance(to: at(26))
        sessions["shortBreak"] = session
        _ = session.advance(to: at(30))
        sessions["waiting"] = session
        for round in 1...3 {
            session.startNextFocus(at: at(Double(round) * 30))
            _ = session.advance(to: at(Double(round) * 30 + (round == 3 ? 26 : 30)))
        }
        sessions["longBreak"] = session
        var timer = FocusSession(.timer(minutes: 5), at: at(0))
        sessions["timer"] = timer
        timer.pause(at: at(5))
        sessions["over"] = timer
        sessions["stopwatch"] = FocusSession(.stopwatch, at: at(0))
        #expect(session.phase == .longBreak)
        #expect(timer.isOver)

        let event = FocusSession.Event(ending: ending, at: date(0), stretch: nil)
        #expect(Set(sessions.filter { $0.value.isJustAfter(event) }.keys) == expected)
    }

    @Test func whatMakesNoSenseChangesNothing() {
        func expectNoChange(_ session: FocusSession, _ changes: [(inout FocusSession) -> Void]) {
            for change in changes {
                var changed = session
                change(&changed)
                #expect(changed == session)
            }
        }
        let later = at(31)
        let pause: (inout FocusSession) -> Void = { $0.pause(at: later) }
        let resume: (inout FocusSession) -> Void = { $0.resume(at: later) }
        let next: (inout FocusSession) -> Void = { $0.startNextFocus(at: later) }
        let sleep: (inout FocusSession) -> Void = { $0.sleep(at: later) }

        var waiting = pomodoro()
        _ = waiting.advance(to: at(30))
        expectNoChange(waiting, [pause, resume, sleep])

        var over = FocusSession(.timer(minutes: 5), at: at(0))
        _ = over.advance(to: at(5))
        expectNoChange(over, [pause, resume, next, sleep])

        let running = FocusSession(.timer(minutes: 45), at: at(0))
        expectNoChange(running, [resume, next])
        expectNoChange(FocusSession(.stopwatch, at: at(0)), [resume, next])

        var paused = running
        paused.pause(at: at(10))
        expectNoChange(paused, [pause, next, sleep])
    }
}
