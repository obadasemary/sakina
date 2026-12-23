import Foundation
import SakinaKit
import Testing

struct PrayerAlertModeTests {
    private static let dhuhr = PrayerEvent(prayer: .dhuhr, time: Date(timeIntervalSince1970: 25_000))

    @Test(arguments: [
        (PrayerAlertMode.adhan, PrayerAlert.adhan(dhuhr), PrayerAlert.adhan(dhuhr)),
        (.silent, .adhan(dhuhr), .silent(dhuhr)),
        (.off, .adhan(dhuhr), nil),
        (.adhan, .lateNotice(dhuhr), .lateNotice(dhuhr)),
        (.silent, .lateNotice(dhuhr), .lateNotice(dhuhr)),
        (.off, .lateNotice(dhuhr), nil),
    ] as [(PrayerAlertMode, PrayerAlert, PrayerAlert?)])
    func decidesWhatToShow(mode: PrayerAlertMode, planned: PrayerAlert, shown: PrayerAlert?) {
        #expect(mode.alert(for: planned) == shown)
    }

    @Test func switchingAPrayerOnLaterDoesNotReplayIt() throws {
        let cairo = PrayerLocation(
            latitude: 30.0444, longitude: 31.2357,
            timeZoneID: "Africa/Cairo", countryCode: "EG", displayName: "Cairo"
        )
        let scheduler = PrayerScheduler(location: cairo, settings: PrayerSettings(preset: .egypt))
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let next = try #require(scheduler.next(after: start))
        var planner = PrayerAlertPlanner(scheduler: scheduler, now: start)

        let whileOff = planner.timerFired(at: next.time)
        #expect(whileOff.compactMap(PrayerAlertMode.off.alert).isEmpty)

        let soonAfter = next.time.addingTimeInterval(20)
        #expect(planner.timerFired(at: soonAfter).isEmpty)
        #expect(planner.reschedule(scheduler, at: soonAfter).isEmpty)
        planner.sleep()
        #expect(planner.wake(at: next.time.addingTimeInterval(300)).isEmpty)
    }
}
