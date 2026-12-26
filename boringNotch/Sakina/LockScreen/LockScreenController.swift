import AppKit
import Combine
import Defaults
import Observation
import SakinaKit

@MainActor
@Observable
final class LockScreenItemModel {
    var item: LockScreenItem?
}

@MainActor
final class LockScreenController {
    static let shared = LockScreenController()

    enum Absence {
        case screenSaver, displaySleep, sleep, otherUser

        static var current: Set<Absence> {
            var absences: Set<Absence> = []
            if !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.ScreenSaver.Engine").isEmpty {
                absences.insert(.screenSaver)
            }
            if CGDisplayIsAsleep(CGMainDisplayID()) != 0 {
                absences.insert(.displaySleep)
            }
            let session = CGSessionCopyCurrentDictionary() as? [String: Any]
            if session?[kCGSessionOnConsoleKey] as? Bool == false {
                absences.insert(.otherUser)
            }
            return absences
        }
    }

    private static let settlingTime: Duration = .seconds(5)
    private static let macOSVersion = ProcessInfo.processInfo.operatingSystemVersion.majorVersion

    private let functions: SkyLightFunctions?
    private let currentAbsences: () -> Set<Absence>
    private let model = LockScreenItemModel()
    private var windows: [LockScreenWindow] = []
    private var space: Int32?
    private var isLocked = false
    private var absences: Set<Absence> = []
    private var isFollowingItem = false
    private var publishedFacts: AnyCancellable?
    private var settlingTask: Task<Void, Never>?

    init(
        functions: SkyLightFunctions? = .system(),
        currentAbsences: @escaping () -> Set<Absence> = { Absence.current }
    ) {
        self.functions = functions
        self.currentAbsences = currentAbsences
    }

    var isAvailable: Bool {
        functions != nil
    }

    var status: LockScreenGate.Status {
        gate.status(isAvailable: isAvailable)
    }

    func start() {
        change { $0.launched(macOSVersion: Self.macOSVersion) }
        let session = DistributedNotificationCenter.default()
        session.observe(Notification.Name("com.apple.screensaver.didstart"), for: self) {
            $0.began(.screenSaver)
        }
        session.observe(Notification.Name("com.apple.screensaver.didstop"), for: self) {
            $0.ended(.screenSaver)
        }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.observe(NSWorkspace.screensDidSleepNotification, for: self) { $0.began(.displaySleep) }
        workspace.observe(NSWorkspace.screensDidWakeNotification, for: self) { $0.ended(.displaySleep) }
        workspace.observe(NSWorkspace.willSleepNotification, for: self) { $0.began(.sleep) }
        workspace.observe(NSWorkspace.didWakeNotification, for: self) { $0.ended(.sleep) }
        workspace.observe(NSWorkspace.sessionDidResignActiveNotification, for: self) { $0.began(.otherUser) }
        workspace.observe(NSWorkspace.sessionDidBecomeActiveNotification, for: self) { $0.ended(.otherUser) }
        absences = currentAbsences()
        NotchSlotController.shared.lockedScreen = { [weak self] in self?.screen }
        lockChanged(to: ScreenLock.shared.isLocked)
    }

    func turn(on isOn: Bool) {
        change { $0.turn(on: isOn, macOSVersion: Self.macOSVersion) }
        update()
    }

    func lockChanged(to isLocked: Bool) {
        guard isLocked != self.isLocked else { return }
        self.isLocked = isLocked
        if !isLocked {
            absences.remove(.screenSaver)
        }
        update()
        if !isLocked {
            settle()
        }
    }

    func screensChanged() {
        closeWindows()
        update()
    }

    func began(_ absence: Absence) {
        absences.insert(absence)
        update()
        if absence == .sleep {
            settle()
        }
    }

    func ended(_ absence: Absence) {
        absences.remove(absence)
        update()
    }

    func quit() {
        isLocked = false
        closeWindows()
        settle()
    }

    private var isPresenting: Bool {
        isLocked && absences.isEmpty && status == .on && !LockScreenDisplay.current.isEmpty
    }

    private var screen: NotchScreen? {
        guard isPresenting else { return nil }
        return NotchScreen(
            id: "lock screen", isLocked: true,
            allowedWhileLocked: LockScreenItem.activities(showing: .current, .current)
        )
    }

    private func update() {
        NotchSlotController.shared.lockedScreenChanged()
        guard isPresenting else {
            publishedFacts = nil
            closeWindows()
            return
        }
        followPublishedFacts()
        followItem()
    }

    private func followPublishedFacts() {
        guard publishedFacts == nil else { return }
        let music = MusicManager.shared
        let battery = BatteryStatusViewModel.shared
        publishedFacts = Publishers.Merge6(
            music.$isPlaying.map { _ in }, music.$isConnecting.map { _ in }, music.$bundleIdentifier.map { _ in },
            battery.$levelBattery.map { _ in }, battery.$isPluggedIn.map { _ in }, battery.$isCharging.map { _ in }
        )
        .receive(on: DispatchQueue.main)
        .dropFirst(6)
        .sink { [weak self] in
            MainActor.assumeIsolated {
                self?.update()
            }
        }
    }

    private func followItem() {
        guard !isFollowingItem else {
            show(currentItem)
            return
        }
        isFollowingItem = true
        let item = withObservationTracking {
            currentItem
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.isFollowingItem = false
                self?.update()
            }
        }
        show(item)
    }

    private var currentItem: LockScreenItem? {
        screen.flatMap { screen in
            LockScreenItem(
                layout: NotchSlotController.shared.layout(on: screen), facts: .current, preferences: .current
            )
        }
    }

    private func show(_ item: LockScreenItem?) {
        guard let item else {
            closeWindows()
            return
        }
        if model.item != item {
            model.item = item
        }
        if windows.isEmpty {
            openWindows()
        }
    }

    private func openWindows() {
        guard let functions else { return }
        settlingTask?.cancel()
        change { $0.willTouchSkyLight() }
        let space = space ?? functions.makeSpaceAboveLockScreen()
        self.space = space
        windows = LockScreenDisplay.current.map { LockScreenWindow(display: $0, item: model) }
        for window in windows {
            window.orderFrontRegardless()
            functions.add(windowNumber: window.windowNumber, to: space)
        }
        settlingTask = Task { [weak self] in
            try? await Task.sleep(for: Self.settlingTime)
            guard !Task.isCancelled else { return }
            self?.settle()
        }
    }

    private func closeWindows() {
        windows.forEach { $0.close() }
        windows = []
        model.item = nil
    }

    private func settle() {
        settlingTask?.cancel()
        settlingTask = nil
        change { $0.settled() }
    }

    private var gate: LockScreenGate {
        Defaults[.lockScreenGate]
            ?? LockScreenGate(isOn: Defaults[.showOnLockScreen], macOSVersion: Self.macOSVersion)
    }

    private func change(_ change: (inout LockScreenGate) -> Void) {
        var gate = gate
        change(&gate)
        guard gate != Defaults[.lockScreenGate] else { return }
        Defaults[.lockScreenGate] = gate
        UserDefaults.standard.synchronize()
    }
}

private extension LockScreenPreferences {
    static var current: LockScreenPreferences {
        LockScreenPreferences(
            showsMedia: Defaults[.lockScreenMedia], showsTimer: Defaults[.lockScreenTimer],
            showsHeadphones: Defaults[.lockScreenHeadphones], showsCharging: Defaults[.lockScreenCharging],
            showsAdhan: Defaults[.lockScreenAdhan], showsCover: Defaults[.lockScreenCover]
        )
    }
}

@MainActor
private extension LockScreenFacts {
    static var current: LockScreenFacts {
        let focus = FocusController.shared
        return LockScreenFacts(
            media: media, timer: LockScreenTimer(focus.tracker.session, at: focus.now), chargingPercent: chargingPercent,
            prayer: AdhanController.shared.currentAlert
        )
    }

    private static var media: Media? {
        let music = MusicManager.shared
        guard music.isPlaying || music.isConnecting else { return nil }
        return music.quranPlayer == nil ? .song(isFromMusicApp: music.isMusicApp) : .radio
    }

    private static var chargingPercent: Int? {
        let battery = BatteryStatusViewModel.shared
        guard battery.isPluggedIn, battery.isCharging, PowerAlerts.shared.alert == nil else { return nil }
        return Int(battery.levelBattery)
    }
}
