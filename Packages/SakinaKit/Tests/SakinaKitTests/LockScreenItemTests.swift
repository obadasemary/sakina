import Foundation
import Testing
@testable import SakinaKit

struct LockScreenItemTests {
    private static let noon = Date(timeIntervalSince1970: 1_766_000_000)
    private static let dhuhr = PrayerEvent(prayer: .dhuhr, time: noon)
    private static let timer = LockScreenTimer.left(until: noon.addingTimeInterval(1112))
    private static let facts = LockScreenFacts(
        media: .song(isFromMusicApp: true), timer: timer, chargingPercent: 82, prayer: .adhan(dhuhr)
    )

    private func item(
        _ id: NotchActivityID?,
        sharing sharedTimer: NotchActivityID? = nil,
        facts: LockScreenFacts = facts,
        preferences: LockScreenPreferences = LockScreenPreferences()
    ) -> LockScreenItem? {
        LockScreenItem(
            layout: NotchSlotLayout(
                wings: id, sharedTimer: sharedTimer, row: nil, header: nil, blocksHoverOpen: false
            ),
            facts: facts, preferences: preferences
        )
    }

    @Test(arguments: [
        (.music, .song(showsCover: true, timer: nil)),
        (.focusTimer, .timer(timer)),
        (.focusFinished, .timerFinished),
        (.headphones, .headphones),
        (.power, .charging(percent: 82)),
        (.adhan, .adhan(.dhuhr, at: noon, isSounding: true)),
    ] as [(NotchActivityID, LockScreenItem)])
    func everyAllowedActivityMakesItsItem(id: NotchActivityID, expected: LockScreenItem) {
        #expect(item(id) == expected)
    }

    @Test func radioIsNotASong() {
        #expect(item(.music, facts: LockScreenFacts(media: .radio)) == .radio(timer: nil))
    }

    @Test(arguments: [
        .taskStart, .companion, .dhikr, .hud, .songTitle, .linkCleaned, .keepAwake, .keepAwakeEnded, .airDropSent,
        "added-later",
    ] as [NotchActivityID])
    func everythingElseShowsNothing(id: NotchActivityID) {
        #expect(item(id) == nil)
        #expect(!LockScreenItem.activities(showing: Self.facts, LockScreenPreferences()).contains(id))
    }

    @Test func anEmptyNotchShowsNothing() {
        #expect(item(nil) == nil)
    }

    @Test func aSilentAlertHasNoBars() {
        let facts = LockScreenFacts(prayer: .silent(Self.dhuhr))
        #expect(item(.adhan, facts: facts) == .adhan(.dhuhr, at: Self.noon, isSounding: false))
    }

    @Test func aLateNoticeShowsNothing() {
        #expect(item(.adhan, facts: LockScreenFacts(prayer: .lateNotice(Self.dhuhr))) == nil)
    }

    @Test(arguments: [
        (.music, LockScreenPreferences(showsMedia: false)),
        (.focusTimer, LockScreenPreferences(showsTimer: false)),
        (.focusFinished, LockScreenPreferences(showsTimer: false)),
        (.headphones, LockScreenPreferences(showsHeadphones: false)),
        (.power, LockScreenPreferences(showsCharging: false)),
        (.adhan, LockScreenPreferences(showsAdhan: false)),
    ] as [(NotchActivityID, LockScreenPreferences)])
    func aSwitchedOffItemIsNotAllowed(id: NotchActivityID, preferences: LockScreenPreferences) {
        #expect(item(id, preferences: preferences) == nil)
        #expect(!LockScreenItem.activities(showing: Self.facts, preferences).contains(id))
        #expect(LockScreenItem.activities(showing: Self.facts, LockScreenPreferences()).contains(id))
    }

    @Test(arguments: [(true, true, true), (false, true, false), (true, false, false), (false, false, false)])
    func theCoverNeedsAMusicAppAndTheSwitch(isFromMusicApp: Bool, isOn: Bool, expected: Bool) {
        let item = item(
            .music, facts: LockScreenFacts(media: .song(isFromMusicApp: isFromMusicApp)),
            preferences: LockScreenPreferences(showsCover: isOn)
        )
        #expect(item == .song(showsCover: expected, timer: nil))
    }

    @Test func aSongOrTheRadioSharesTheWingsWithATimer() {
        #expect(item(.music, sharing: .focusTimer) == .song(showsCover: true, timer: Self.timer))
        let radio = LockScreenFacts(media: .radio, timer: Self.timer)
        #expect(item(.music, sharing: .focusTimer, facts: radio) == .radio(timer: Self.timer))
    }

    @Test func aSharedTimerIsDroppedWhenTimersAreOffOrOver() {
        let off = LockScreenPreferences(showsTimer: false)
        #expect(item(.music, sharing: .focusTimer, preferences: off) == .song(showsCover: true, timer: nil))
        let over = LockScreenFacts(media: .song(isFromMusicApp: true))
        #expect(item(.music, sharing: .focusTimer, facts: over) == .song(showsCover: true, timer: nil))
        #expect(item(.focusTimer, facts: over) == nil)
    }

    @Test func itemsCarryNoText() {
        let items: [LockScreenItem] = [
            .song(showsCover: true, timer: .paused(at: 5)), .radio(timer: .spent(since: Self.noon)), .timer(Self.timer),
            .timerFinished, .headphones, .charging(percent: 82),
        ]
        for item in items {
            #expect(!containsText(item))
        }
    }

    private func containsText(_ value: Any) -> Bool {
        value is String || Mirror(reflecting: value).children.contains { containsText($0.value) }
    }
}

struct LockedNotchTests {
    private let start = Date(timeIntervalSince1970: 1_766_000_000)

    private func moment(_ seconds: TimeInterval) -> NotchMoment {
        NotchMoment(date: start.addingTimeInterval(seconds), awakeTime: 1000 + seconds)
    }

    private func screen(
        _ facts: LockScreenFacts, _ preferences: LockScreenPreferences = LockScreenPreferences()
    ) -> NotchScreen {
        NotchScreen(
            id: "lock", isLocked: true, allowedWhileLocked: LockScreenItem.activities(showing: facts, preferences)
        )
    }

    @Test func aTaskAlertDoesNotHideMusic() {
        var slot = NotchSlot()
        let screen = screen(LockScreenFacts(media: .song(isFromMusicApp: true)))
        slot.post(.music(isPlaying: true), at: moment(0))
        slot.post(.taskStart(until: start.addingTimeInterval(600)), at: moment(0))
        _ = slot.update(screens: [screen], at: moment(0))
        #expect(slot.layout(on: screen).wings == .music)
    }

    @Test func aSwitchedOffAdhanDoesNotHideMusic() {
        var slot = NotchSlot()
        let facts = LockScreenFacts(
            media: .radio, prayer: .adhan(PrayerEvent(prayer: .asr, time: start))
        )
        let screen = screen(facts, LockScreenPreferences(showsAdhan: false))
        slot.post(.music(isPlaying: true), at: moment(0))
        slot.post(.prayerAlert(isAdhan: true), at: moment(0))
        _ = slot.update(screens: [screen], at: moment(0))
        #expect(slot.layout(on: screen).wings == .music)
    }

    @Test func pausedMusicDoesNotHideATimer() {
        var slot = NotchSlot()
        let screen = screen(LockScreenFacts(timer: .paused(at: 60)))
        slot.post(.music(isPlaying: false), at: moment(0))
        slot.post(.focusTimer(FocusSession(.timer(minutes: 1), at: moment(0)))!, at: moment(0))
        _ = slot.update(screens: [screen], at: moment(0))
        #expect(slot.layout(on: screen).wings == .focusTimer)
    }

    @Test func aLateNoticeWaitsForTheUnlock() {
        var slot = NotchSlot()
        let locked = screen(LockScreenFacts(prayer: .lateNotice(PrayerEvent(prayer: .fajr, time: start))))
        slot.post(.prayerAlert(isAdhan: false), at: moment(0))
        let first = slot.update(screens: [locked], at: moment(0))
        #expect(first.isEmpty)
        let second = slot.update(screens: [locked], at: moment(3600))
        #expect(second.isEmpty)
        let third = slot.update(screens: [NotchScreen(id: "main")], at: moment(3601))
        #expect(third == [.shown(.adhan)])
    }

    @Test func aSilentAlertIsShownOnceOnTheLockScreen() {
        var slot = NotchSlot()
        let locked = screen(LockScreenFacts(prayer: .silent(PrayerEvent(prayer: .fajr, time: start))))
        slot.post(.prayerAlert(isAdhan: false), at: moment(0))
        let first = slot.update(screens: [locked], at: moment(0))
        #expect(first == [.shown(.adhan)])
        let second = slot.update(screens: [locked], at: moment(30))
        #expect(second == [.ended(.adhan, .expired)])
    }

    @Test func aLowBatteryIsNotUsedUpByTheLockScreen() {
        var slot = NotchSlot()
        slot.post(.lowBattery(at: start), at: moment(0))
        let first = slot.update(screens: [screen(LockScreenFacts())], at: moment(5))
        #expect(first.isEmpty)
        let second = slot.update(screens: [NotchScreen(id: "main")], at: moment(10))
        #expect(second == [.shown(.power)])
    }

    @Test func headphonesAreNotShownLaterWhenTheMacUnlocks() {
        var slot = NotchSlot()
        let locked = screen(LockScreenFacts(), LockScreenPreferences(showsHeadphones: false))
        slot.post(.headphones(), at: moment(0))
        let first = slot.update(screens: [locked], at: moment(0))
        #expect(first == [.ended(.headphones, .skipped)])
        let second = slot.update(screens: [NotchScreen(id: "main")], at: moment(1))
        #expect(second.isEmpty)
    }
}

struct LockScreenTimerTests {
    private let start = Date(timeIntervalSince1970: 1_766_000_000)

    private func moment(_ seconds: TimeInterval) -> NotchMoment {
        NotchMoment(date: start.addingTimeInterval(seconds), awakeTime: 1000 + seconds)
    }

    @Test func aTimerCountsDownToItsEnd() throws {
        let session = FocusSession(.timer(minutes: 20), taskName: "Secret", at: moment(0))
        let timer = try #require(LockScreenTimer(session, at: moment(10.4)))
        #expect(timer == .left(until: start.addingTimeInterval(1200)))
        let tick = timer.firstTick(at: start.addingTimeInterval(10.4))
        #expect(tick <= start.addingTimeInterval(10.4))
        #expect(timer.seconds(at: tick) == 1190)
        #expect(timer.seconds(at: tick.addingTimeInterval(1)) == 1189)
        #expect(timer.seconds(at: start.addingTimeInterval(2000)) == 0)
    }

    @Test func aStopwatchCountsUp() throws {
        let timer = try #require(LockScreenTimer(FocusSession(.stopwatch, at: moment(0)), at: moment(75.9)))
        let tick = timer.firstTick(at: start.addingTimeInterval(75.9))
        #expect(timer.seconds(at: tick) == 75)
        #expect(timer.seconds(at: tick.addingTimeInterval(1)) == 76)
    }

    @Test func aPausedTimerStandsStill() throws {
        var session = FocusSession(.timer(minutes: 1), at: moment(0))
        session.pause(at: moment(19.5))
        let timer = try #require(LockScreenTimer(session, at: moment(300)))
        #expect(timer == .paused(at: 41))
        #expect(timer.seconds(at: start.addingTimeInterval(900)) == 41)
    }

    @Test func nothingWithoutARunningSession() {
        #expect(LockScreenTimer(nil, at: moment(0)) == nil)
        var session = FocusSession(.timer(minutes: 1), at: moment(0))
        _ = session.advance(to: moment(61))
        #expect(LockScreenTimer(session, at: moment(61)) == nil)
    }
}
