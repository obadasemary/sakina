import Foundation
import SakinaKit
import Testing

struct ExistingActivitiesTests {
    @Test func theArbiterChoosesWhatTheChainChose() {
        var compared = 0
        var skipped = 0
        var unexpected: [LegacyState] = []
        for state in LegacyState.all {
            let intended = intendedDifferences(state)
            if intended.isEmpty {
                compared += 1
            } else {
                skipped += 1
            }
            if differences(legacy(state), arbiter(state), isOpen: state.isOpen) != intended {
                unexpected.append(state)
            }
        }
        #expect(LegacyState.all.count == 6_144)
        #expect(skipped == 824)
        #expect(compared == 5_320)
        #expect(unexpected.isEmpty, "\(unexpected.count) states differ unexpectedly, first: \(unexpected.prefix(5))")
    }

    @Test func musicStaysWhenPowerNoticesAreOff() {
        let reason: Comment = "a notice that is switched off is never posted, so it hides nothing"
        let playing = LegacyState(power: true, music: true)
        #expect(legacy(playing).wings == nil, reason)
        #expect(arbiter(playing).wings == .music, reason)
        let idle = LegacyState(power: true, face: true)
        #expect(legacy(idle).wings == nil, reason)
        #expect(arbiter(idle).wings == .face, reason)
    }

    @Test func theSongTitleHidesUnderAPowerNotice() {
        let reason: Comment = "a notice at system level keeps the row clear"
        let state = LegacyState(power: true, powerNoticesOn: true, music: true, sneak: .title)
        #expect(legacy(state).row == .songTitle, reason)
        #expect(arbiter(state).row == nil, reason)
    }

    @Test func onlyVisibleThingsBlockHover() {
        let reason: Comment = "what cannot be seen has nothing to click or drag"
        let hiddenTitle = LegacyState(sneak: .title, isHidden: true)
        let coveredTitle = LegacyState(power: true, powerNoticesOn: true, sneak: .title)
        let coveredAdhan = LegacyState(power: true, powerNoticesOn: true, adhan: true)
        let coveredBar = LegacyState(power: true, powerNoticesOn: true, inline: true, sneak: .hud)
        for state in [hiddenTitle, coveredTitle, coveredAdhan, coveredBar] {
            #expect(legacy(state).blocksHoverOpen, reason)
            #expect(!arbiter(state).blocksHoverOpen, reason)
        }
    }

    @Test func theRequestsKeepTodaysTimes() {
        let timed: [(NotchRequest, NotchRequest.Lifetime)] = [
            (.power(), .seconds(3)),
            (.hud(inline: false, showsInOpenNotch: true, for: 2), .seconds(2)),
            (.songTitle(for: 5), .seconds(5)),
            (.dhikr(), .seconds(8)),
        ]
        for (request, lifetime) in timed {
            #expect(request.lifetime == lifetime)
            #expect(request.whenBlocked == .skip)
        }
        let waiting: [(NotchRequest, NotchRequest.Lifetime)] = [
            (.prayerAlert(isAdhan: true), .untilWithdrawn),
            (.prayerAlert(isAdhan: false), .seconds(PrayerAlertQueue.noticeDuration)),
            (.music(isPlaying: true), .untilWithdrawn),
            (.face(), .untilWithdrawn),
        ]
        for (request, lifetime) in waiting {
            #expect(request.lifetime == lifetime)
            #expect(request.whenBlocked == .wait(until: nil))
        }
        #expect(NotchRequest.music(isPlaying: true).isActive)
        #expect(!NotchRequest.music(isPlaying: false).isActive)
    }

    private func legacy(_ s: LegacyState) -> NotchSlotLayout {
        let title = s.sneak == .title && !s.adhan, hud = s.sneak == .hud
        let wings: NotchActivityID? =
            s.isOpen ? nil
            : s.power && s.powerNoticesOn ? .power
            : hud && s.inline ? .hud
            : s.adhan ? .adhan
            : !s.power && s.music && !s.isHidden ? .music
            : !s.power && !s.music && s.face && !s.isHidden ? .face
            : nil
        let row: NotchActivityID? =
            s.isOpen ? nil
            : hud && !s.inline ? .hud
            : title && !s.isHidden ? .songTitle
            : s.dhikr && !s.isHidden && !s.isFullScreen && !hud && !title && !s.adhan && !(s.power && s.powerNoticesOn) ? .dhikr
            : nil
        let header: NotchActivityID? = !s.isOpen ? nil : hud && s.hudInHeader ? .hud : s.adhan ? .adhan : nil
        return NotchSlotLayout(wings: wings, sharedTimer: nil, row: row, header: header, blocksHoverOpen: hud || title || s.adhan)
    }

    private func requests(for s: LegacyState) -> [NotchRequest] {
        var requests: [NotchRequest] = []
        if s.power && s.powerNoticesOn { requests.append(.power()) }
        if s.adhan { requests.append(.prayerAlert(isAdhan: true)) }
        if s.music { requests.append(.music(isPlaying: true)) }
        if s.face && !s.music { requests.append(.face()) }
        if s.dhikr { requests.append(.dhikr()) }
        switch s.sneak {
        case .none: break
        case .hud: requests.append(.hud(inline: s.inline, showsInOpenNotch: s.hudInHeader, for: 1.5))
        case .title: requests.append(.songTitle(for: 5))
        }
        return requests
    }

    private func arbiter(_ s: LegacyState) -> NotchSlotLayout {
        var slot = NotchSlot()
        let now = NotchMoment(date: Date(timeIntervalSince1970: 0), awakeTime: 0)
        requests(for: s).forEach { slot.post($0, at: now) }
        return slot.layout(
            on: NotchScreen(id: "main", isOpen: s.isOpen, isNotchHidden: s.isHidden, isFullScreen: s.isFullScreen)
        )
    }

    private func differences(_ old: NotchSlotLayout, _ new: NotchSlotLayout, isOpen: Bool) -> Set<Field> {
        var fields: Set<Field> = []
        if isOpen {
            if old.header != new.header { fields.insert(.header) }
            return fields
        }
        if old.wings != new.wings { fields.insert(.wings) }
        if old.row != new.row { fields.insert(.row) }
        if old.blocksHoverOpen != new.blocksHoverOpen { fields.insert(.hover) }
        return fields
    }

    private func intendedDifferences(_ s: LegacyState) -> Set<Field> {
        guard !s.isOpen else { return [] }
        let notice = s.power && s.powerNoticesOn
        let inlineBar = s.sneak == .hud && s.inline
        let rowBar = s.sneak == .hud && !s.inline
        let title = s.sneak == .title && !s.adhan

        let activityStays = s.power && !s.powerNoticesOn && !s.isHidden && (s.music || s.face)
            && !s.adhan && !inlineBar
        let titleUnderNotice = notice && title && !s.isHidden
        let hiddenTitle = title && s.isHidden
        let coveredByNotice = notice && !rowBar && (s.adhan || title || inlineBar)

        var fields: Set<Field> = []
        if activityStays { fields.insert(.wings) }
        if titleUnderNotice { fields.insert(.row) }
        if hiddenTitle || coveredByNotice { fields.insert(.hover) }
        return fields
    }
}

private enum Field {
    case wings, row, header, hover
}

private struct LegacyState {
    enum Sneak: CaseIterable {
        case none, hud, title
    }

    var power = false
    var powerNoticesOn = false
    var adhan = false
    var music = false
    var face = false
    var dhikr = false
    var inline = false
    var hudInHeader = false
    var sneak = Sneak.none
    var isHidden = false
    var isFullScreen = false
    var isOpen = false

    static let all: [LegacyState] = {
        let flags: [WritableKeyPath<LegacyState, Bool>] = [
            \.power, \.powerNoticesOn, \.adhan, \.music, \.face, \.dhikr,
            \.inline, \.hudInHeader, \.isHidden, \.isFullScreen, \.isOpen,
        ]
        var states = Sneak.allCases.map { LegacyState(sneak: $0) }
        for flag in flags {
            states += states.map { state in
                var state = state
                state[keyPath: flag] = true
                return state
            }
        }
        return states
    }()
}
