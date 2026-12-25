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
