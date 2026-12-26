import Foundation
import SakinaKit
import Testing

struct MacFocusTests {
    private static let maghrib = PrayerEvent(prayer: .maghrib, time: Date(timeIntervalSince1970: 25_000))

    @Test(arguments: [
        (true, true, .on),
        (true, false, .off),
        (true, nil, .unknown),
        (false, true, .notAllowed),
        (false, false, .notAllowed),
        (false, nil, .notAllowed),
    ] as [(Bool, Bool?, MacFocus)])
    func trustsTheStatusOnlyWhenAllowed(isAllowed: Bool, isFocused: Bool?, focus: MacFocus) {
        #expect(MacFocus(isAllowed: isAllowed, isFocused: isFocused) == focus)
    }

    @Test(arguments: [
        (true, .on, .silent(maghrib)),
        (true, .off, .adhan(maghrib)),
        (true, .unknown, .adhan(maghrib)),
        (true, .notAllowed, .adhan(maghrib)),
        (false, .on, .adhan(maghrib)),
    ] as [(Bool, MacFocus, PrayerAlert)])
    func quietsTheAdhanOnlyDuringAKnownFocus(isOn: Bool, focus: MacFocus, shown: PrayerAlert) {
        #expect(PrayerAlert.adhan(Self.maghrib).quieted(isOn: isOn, during: focus) == shown)
    }

    @Test(arguments: [PrayerAlert.silent(maghrib), .lateNotice(maghrib)])
    func leavesAlertsWithoutSoundAsTheyAre(alert: PrayerAlert) {
        #expect(alert.quieted(isOn: true, during: .on) == alert)
    }

    @Test func readsTheFocusOnlyForAnAdhanWithTheSettingOn() {
        var reads = 0
        func focus() -> MacFocus {
            reads += 1
            return .on
        }
        _ = PrayerAlert.adhan(Self.maghrib).quieted(isOn: false, during: focus())
        _ = PrayerAlert.lateNotice(Self.maghrib).quieted(isOn: true, during: focus())
        #expect(reads == 0)
        _ = PrayerAlert.adhan(Self.maghrib).quieted(isOn: true, during: focus())
        #expect(reads == 1)
    }
}
