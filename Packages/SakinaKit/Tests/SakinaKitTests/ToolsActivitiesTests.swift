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
