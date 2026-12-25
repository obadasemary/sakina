import Foundation
import SakinaKit
import Testing

struct DayActivitiesTests {
    private let main = NotchScreen(id: "main")

    @Test func aTaskStartTakesTheWingsAndTheRow() {
        let request = NotchRequest.taskStart(until: date(3600))
        #expect(request.id == "taskStart")
        #expect(request.priority == .timely)
        #expect(request.places == [.wings, .row, .header])
        #expect(request.lifetime == .seconds(30))
        #expect(request.whenBlocked == .wait(until: date(3600)))
        #expect(request.visibility == .always)
        #expect(request.blocksHoverOpen)
    }

    @Test func aTaskWaitsForTheAdhanUntilItsEnd() {
        var slot = NotchSlot()
        slot.post(.prayerAlert(isAdhan: true), at: at(0))
        slot.post(.taskStart(until: date(300)), at: at(0))
        expect([.shown(.adhan)], from: &slot, at: 0)

        var late = slot
        expect([], from: &late, at: 299)
        expect([.ended(.taskStart, .waitedTooLong)], from: &late, at: 300)

        slot.withdraw(.adhan)
        expect([.shown(.taskStart)], from: &slot, at: 200)
        #expect(slot.layout(on: main).wings == .taskStart)
        #expect(slot.layout(on: main).row == .taskStart)
        expect([.ended(.taskStart, .expired)], from: &slot, at: 230)
    }

    @Test func aCoveredTaskAlertComesBack() {
        var slot = NotchSlot()
        slot.post(.taskStart(until: date(3600)), at: at(0))
        expect([.shown(.taskStart)], from: &slot, at: 0)
        slot.post(.hud(inline: true, showsInOpenNotch: true, for: 2), at: at(10))
        expect([.shown(.hud)], from: &slot, at: 10)
        #expect(slot.layout(on: main).wings == .hud)
        expect([.ended(.hud, .expired), .shown(.taskStart)], from: &slot, at: 12)
        #expect(slot.layout(on: main).wings == .taskStart)
    }

    @Test func aTimerAsksForTheWingsUntilItEnds() throws {
        let request = try #require(NotchRequest.focusTimer(FocusSession(.stopwatch, at: at(0))))
        #expect(request.id == "focusTimer")
        #expect(request.priority == .timer)
        #expect(request.places == [.wings])
        #expect(request.isActive)
        #expect(request.lifetime == .untilWithdrawn)
        #expect(request.whenBlocked == .wait(until: nil))
        #expect(request.visibility == .unlessNotchHidden)
        #expect(!request.blocksHoverOpen)
    }

    @Test func timeIsUpTakesTheWingsAndTheRow() {
        let request = NotchRequest.focusFinished(at: date(100))
        #expect(request.id == "focusFinished")
        #expect(request.priority == .timely)
        #expect(request.places == [.wings, .row, .header])
        #expect(request.isActive)
        #expect(request.lifetime == .seconds(30))
        #expect(request.whenBlocked == .wait(until: date(700)))
        #expect(request.visibility == .always)
        #expect(request.blocksHoverOpen)
    }

    @Test(arguments: [FocusSession.Phase.focus, .shortBreak])
    func aRunningTimerSharesTheWingsWithMusic(phase: FocusSession.Phase) throws {
        var session = FocusSession(.pomodoro(FocusLengths()), at: at(0))
        if phase == .shortBreak { _ = session.advance(to: at(1500)) }
        #expect(session.phase == phase)
        var slot = NotchSlot()
        slot.post(.music(isPlaying: true), at: at(1500))
        slot.post(try #require(.focusTimer(session)), at: at(1500))
        #expect(slot.layout(on: main).wings == .music)
        #expect(slot.layout(on: main).sharedTimer == .focusTimer)
    }

    @Test func aPausedTimerShowsOnlyWithoutMusic() throws {
        var session = FocusSession(.timer(minutes: 25), at: at(0))
        session.pause(at: at(60))
        var slot = NotchSlot()
        slot.post(.music(isPlaying: true), at: at(60))
        slot.post(try #require(.focusTimer(session)), at: at(60))
        #expect(slot.layout(on: main).wings == .music)
        #expect(slot.layout(on: main).sharedTimer == nil)
        slot.withdraw(.music)
        #expect(slot.layout(on: main).wings == .focusTimer)
    }

    @Test func aWaitingPomodoroShowsNothing() {
        var session = FocusSession(.pomodoro(FocusLengths()), at: at(0))
        _ = session.advance(to: at(1800))
        #expect(session.phase == .waiting)
        #expect(NotchRequest.focusTimer(session) == nil)
        #expect(NotchRequest.focusTimer(nil) == nil)
    }

    @Test func aTimerThatIsOverShowsNothing() {
        var session = FocusSession(.timer(minutes: 5), at: at(0))
        session.pause(at: at(300))
        #expect(session.isOver)
        #expect(NotchRequest.focusTimer(session) == nil)
    }

    @Test func timeIsUpWaitsTenMinutesForTheAdhan() {
        var slot = NotchSlot()
        slot.post(.prayerAlert(isAdhan: true), at: at(0))
        slot.post(.focusFinished(at: date(0)), at: at(0))
        expect([.shown(.adhan)], from: &slot, at: 0)

        var late = slot
        expect([.ended(.focusFinished, .waitedTooLong)], from: &late, at: 660)
        late.withdraw(.adhan)
        expect([], from: &late, at: 660)
        #expect(late.layout(on: main).wings == nil)

        slot.withdraw(.adhan)
        expect([.shown(.focusFinished)], from: &slot, at: 540)
        #expect(slot.layout(on: main).wings == .focusFinished)
        #expect(slot.layout(on: main).row == .focusFinished)
        expect([.ended(.focusFinished, .expired)], from: &slot, at: 570)
    }

    @Test func aSecondTimeIsUpReplacesOneThatWaits() {
        var slot = NotchSlot()
        slot.post(.prayerAlert(isAdhan: true), at: at(0))
        slot.post(.focusFinished(at: date(0)), at: at(0))
        expect([.shown(.adhan)], from: &slot, at: 0)
        slot.post(.focusFinished(at: date(300)), at: at(300))
        expect([], from: &slot, at: 660)
        slot.withdraw(.adhan)
        expect([.shown(.focusFinished)], from: &slot, at: 660)
        expect([.ended(.focusFinished, .expired)], from: &slot, at: 690)
        #expect(slot.layout(on: main).wings == nil)
    }

    @Test(arguments: [true, false])
    func timeIsUpAndATaskComeInOrder(isTaskFirst: Bool) {
        let requests: [NotchRequest] = [.taskStart(until: date(3600)), .focusFinished(at: date(0))]
        let inOrder = isTaskFirst ? requests : requests.reversed()
        let (first, second) = (inOrder[0].id, inOrder[1].id)
        var slot = NotchSlot()
        inOrder.forEach { slot.post($0, at: at(0)) }
        expect([.shown(first)], from: &slot, at: 0)
        #expect(slot.layout(on: main).wings == first)
        #expect(slot.layout(on: main).row == first)
        expect([.ended(first, .expired), .shown(second)], from: &slot, at: 30)
        #expect(slot.layout(on: main).wings == second)
        expect([.ended(second, .expired)], from: &slot, at: 60)
    }

    private func expect(
        _ events: [NotchEvent], from slot: inout NotchSlot, at seconds: TimeInterval,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let actual = slot.update(screens: [main], at: at(seconds))
        #expect(actual == events, sourceLocation: sourceLocation)
    }

    private func at(_ seconds: TimeInterval) -> NotchMoment {
        NotchMoment(date: date(seconds), awakeTime: 1_000 + seconds)
    }

    private func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSince1970: seconds)
    }
}
