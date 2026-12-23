import Foundation
import SakinaKit
import Testing

struct PrayerAlertQueueTests {
    private let fajr = PrayerEvent(prayer: .fajr, time: Date(timeIntervalSince1970: 0))
    private let dhuhr = PrayerEvent(prayer: .dhuhr, time: Date(timeIntervalSince1970: 25_000))
    private let asr = PrayerEvent(prayer: .asr, time: Date(timeIntervalSince1970: 35_000))

    @Test func showsNoticesOneAfterAnother() {
        var queue = PrayerAlertQueue()
        queue.add(.lateNotice(fajr))
        queue.add(.lateNotice(dhuhr))
        #expect(queue.current == .lateNotice(fajr))
        queue.dismissCurrent()
        #expect(queue.current == .lateNotice(dhuhr))
        queue.dismissCurrent()
        #expect(queue.current == nil)
        queue.dismissCurrent()
        #expect(queue.current == nil)
    }

    @Test func showsTheAdhanBeforeWaitingNotices() {
        var queue = PrayerAlertQueue()
        queue.add(.lateNotice(fajr))
        queue.add(.adhan(dhuhr))
        #expect(queue.current == .adhan(dhuhr))
        queue.dismissCurrent()
        #expect(queue.current == .lateNotice(fajr))
    }

    @Test func replacesAPlayingAdhan() {
        var queue = PrayerAlertQueue()
        queue.add(.adhan(dhuhr))
        queue.add(.adhan(asr))
        #expect(queue.current == .adhan(asr))
        queue.dismissCurrent()
        #expect(queue.current == nil)
    }
}
