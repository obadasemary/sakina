import Foundation
import SakinaKit
import Testing

struct PrayerAlertQueueTests {
    private let fajr = PrayerEvent(prayer: .fajr, time: Date(timeIntervalSince1970: 0))
    private let dhuhr = PrayerEvent(prayer: .dhuhr, time: Date(timeIntervalSince1970: 25_000))
    private let asr = PrayerEvent(prayer: .asr, time: Date(timeIntervalSince1970: 35_000))

    private func queue(_ alerts: PrayerAlert...) -> PrayerAlertQueue {
        var queue = PrayerAlertQueue()
        alerts.forEach { queue.add($0) }
        return queue
    }

    @Test func showsNoticesOneAfterAnother() {
        var queue = queue(.lateNotice(fajr), .lateNotice(dhuhr))
        #expect(queue.current == .lateNotice(fajr))
        queue.dismiss(.lateNotice(fajr))
        #expect(queue.current == .lateNotice(dhuhr))
        queue.dismiss(.lateNotice(dhuhr))
        #expect(queue.current == nil)
        queue.dismiss(.lateNotice(dhuhr))
        #expect(queue.current == nil)
    }

    @Test func showsTheAdhanThenTheSilentAlertThenNotices() {
        var queue = queue(.lateNotice(fajr), .silent(dhuhr), .adhan(asr))
        #expect(queue.current == .adhan(asr))
        queue.dismiss(.adhan(asr))
        #expect(queue.current == .silent(dhuhr))
        queue.dismiss(.silent(dhuhr))
        #expect(queue.current == .lateNotice(fajr))
        queue.dismiss(.lateNotice(fajr))
        #expect(queue.current == nil)
    }

    @Test func showsSilentAlertsOneAfterAnother() {
        var queue = queue(.silent(dhuhr), .silent(asr))
        #expect(queue.current == .silent(dhuhr))
        queue.dismiss(.silent(dhuhr))
        #expect(queue.current == .silent(asr))
    }

    @Test func dismissesTheGivenAlertBehindAnAdhan() {
        var queue = queue(.lateNotice(fajr), .silent(dhuhr), .adhan(asr))
        queue.dismiss(.silent(dhuhr))
        #expect(queue.current == .adhan(asr))
        queue.dismiss(.adhan(asr))
        #expect(queue.current == .lateNotice(fajr))
    }

    @Test func ignoresAnAlertThatIsNoLongerQueued() {
        var queue = queue(.lateNotice(fajr), .silent(dhuhr))
        queue.dismiss(.adhan(dhuhr))
        queue.dismiss(.lateNotice(dhuhr))
        queue.dismiss(.silent(fajr))
        #expect(queue == self.queue(.lateNotice(fajr), .silent(dhuhr)))
    }

    @Test func replacesAPlayingAdhan() {
        var queue = queue(.adhan(dhuhr), .adhan(asr))
        #expect(queue.current == .adhan(asr))
        queue.dismiss(.adhan(dhuhr))
        #expect(queue.current == .adhan(asr))
        queue.dismiss(.adhan(asr))
        #expect(queue.current == nil)
    }
}
