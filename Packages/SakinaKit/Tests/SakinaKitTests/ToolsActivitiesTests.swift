import Foundation
import SakinaKit
import Testing

struct ToolsActivitiesTests {
    private let main = NotchScreen(id: "main")

    @Test func aCleanedLinkIsAShortNotice() {
        let request = NotchRequest.linkCleaned()
        #expect(request.id == "linkCleaned")
        #expect(request.priority == .notice)
        #expect(request.places == [.wings])
        #expect(request.isActive)
        #expect(request.lifetime == .seconds(3))
        #expect(request.whenBlocked == .skip)
        #expect(request.visibility == .unlessNotchHidden)
        #expect(!request.blocksHoverOpen)
    }

    @Test func aCleanedLinkCoversMusicForThreeSeconds() {
        var slot = NotchSlot()
        slot.post(.music(isPlaying: true), at: at(0))
        expect([.shown(.music)], from: &slot, at: 0)
        slot.post(.linkCleaned(), at: at(10))
        expect([.shown(.linkCleaned)], from: &slot, at: 10)
        #expect(slot.layout(on: main).wings == .linkCleaned)
        #expect(!slot.layout(on: main).blocksHoverOpen)
        expect([.ended(.linkCleaned, .expired), .shown(.music)], from: &slot, at: 13)
        #expect(slot.layout(on: main).wings == .music)
    }

    @Test(arguments: [NotchRequest.prayerAlert(isAdhan: true), .taskStart(until: Date(timeIntervalSince1970: 3600))])
    func aCleanedLinkNeverCoversAnAlert(alert: NotchRequest) {
        var slot = NotchSlot()
        slot.post(alert, at: at(0))
        expect([.shown(alert.id)], from: &slot, at: 0)
        slot.post(.linkCleaned(), at: at(1))
        expect([.ended(.linkCleaned, .skipped)], from: &slot, at: 1)
        #expect(slot.layout(on: main).wings == alert.id)
        slot.withdraw(alert.id)
        expect([], from: &slot, at: 2)
        #expect(slot.layout(on: main).wings == nil)
    }

    @Test func keepAwakeIsAQuietStatus() {
        let request = NotchRequest.keepAwake()
        #expect(request.id == "keepAwake")
        #expect(request.priority == .status)
        #expect(request.places == [.wings])
        #expect(request.isActive)
        #expect(request.lifetime == .untilWithdrawn)
        #expect(request.whenBlocked == .wait(until: nil))
        #expect(request.visibility == .unlessNotchHidden)
        #expect(!request.blocksHoverOpen)
    }

    @Test func theEndOfKeepAwakeIsAShortNoticeThatWaitsAMinute() {
        let request = NotchRequest.keepAwakeEnded(at: at(0).date)
        #expect(request.id == "keepAwakeEnded")
        #expect(request.priority == .notice)
        #expect(request.places == [.wings])
        #expect(request.lifetime == .seconds(3))
        #expect(request.whenBlocked == .wait(until: at(60).date))
        #expect(request.visibility == .unlessNotchHidden)
        #expect(!request.blocksHoverOpen)
    }

    @Test(arguments: [false, true]) func keepAwakeNeverHidesMusicOrAFocusTimer(isPaused: Bool) throws {
        var focus = FocusSession(.timer(minutes: 25), taskName: nil, at: at(0))
        if isPaused { focus.pause(at: at(1)) }
        for request in [NotchRequest.music(isPlaying: !isPaused), try #require(.focusTimer(focus))] {
            var slot = NotchSlot()
            slot.post(request, at: at(1))
            expect([.shown(request.id)], from: &slot, at: 1)
            slot.post(.keepAwake(), at: at(2))
            expect([], from: &slot, at: 2)
            #expect(slot.layout(on: main).wings == request.id)
            slot.withdraw(request.id)
            expect([.shown(.keepAwake)], from: &slot, at: 9_000)
            #expect(slot.layout(on: main).wings == .keepAwake)
        }
    }

    @Test func keepAwakeCoversTheFace() {
        var slot = NotchSlot()
        slot.post(.keepAwake(), at: at(0))
        slot.post(.face(), at: at(1))
        expect([.shown(.keepAwake)], from: &slot, at: 1)
        #expect(slot.layout(on: main).wings == .keepAwake)
    }

    @Test func theEndCoversMusicForThreeSeconds() {
        var slot = NotchSlot()
        slot.post(.music(isPlaying: true), at: at(0))
        expect([.shown(.music)], from: &slot, at: 0)
        slot.post(.keepAwakeEnded(at: at(10).date), at: at(10))
        expect([.shown(.keepAwakeEnded)], from: &slot, at: 10)
        #expect(slot.layout(on: main).wings == .keepAwakeEnded)
        expect([.ended(.keepAwakeEnded, .expired), .shown(.music)], from: &slot, at: 13)
    }

    @Test func theEndWaitsForAnAdhanUpToAMinute() {
        for (adhanEnd, events) in [
            (59.0, [NotchEvent.shown(.keepAwakeEnded)]), (61, [.ended(.keepAwakeEnded, .waitedTooLong)]),
        ] {
            var slot = NotchSlot()
            slot.post(.prayerAlert(isAdhan: true), at: at(0))
            slot.post(.keepAwakeEnded(at: at(0).date), at: at(0))
            expect([.shown(.adhan)], from: &slot, at: 0)
            slot.withdraw(.adhan)
            expect(events, from: &slot, at: adhanEnd)
        }
    }

    private func expect(
        _ events: [NotchEvent], from slot: inout NotchSlot, at seconds: TimeInterval,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let actual = slot.update(screens: [main], at: at(seconds))
        #expect(actual == events, sourceLocation: sourceLocation)
    }

    private func at(_ seconds: TimeInterval) -> NotchMoment {
        NotchMoment(date: Date(timeIntervalSince1970: seconds), awakeTime: 1_000 + seconds)
    }
}
