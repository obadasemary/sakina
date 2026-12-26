import AppKit
import Defaults
import Observation
import SakinaKit

@MainActor
@Observable
final class ClipboardController {
    enum Access {
        case allowed, willAsk, blocked
    }

    static let shared: ClipboardController = {
        let clipboard = SystemClipboard()
        return ClipboardController(clipboard: clipboard, readAccess: { clipboard.access })
    }()

    private static let checkInterval: TimeInterval = 1
    private static let checkLeeway: DispatchTimeInterval = .milliseconds(300)
    private static let longestGap: Duration = .seconds(2)
    private static let settlingTime: TimeInterval = 0.05
    private static let longestSettling: Duration = .milliseconds(100)

    let recorder: ClipboardRecorder
    private(set) var access: Access
    private(set) var isPaused = Defaults[.clipboardPaused]
    private(set) var lastTrackerCount = 0

    private let readAccess: () -> Access
    private let currentDate: () -> Date
    @ObservationIgnored private var frontApps = FrontApps(current: nil)
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isAsleep = false
    @ObservationIgnored private var isRecording = false
    @ObservationIgnored private var lastCheck = ContinuousClock.now
    @ObservationIgnored private var timer: DispatchSourceTimer?
    @ObservationIgnored private var expiryTask: Task<Void, Never>?
    @ObservationIgnored private var armedExpiry: Date?
    @ObservationIgnored private var settingsTask: Task<Void, Never>?

    init(
        clipboard: any ClipboardAccess, readAccess: @escaping () -> Access, now: @escaping () -> Date = { .now }
    ) {
        recorder = ClipboardRecorder(clipboard: clipboard)
        self.readAccess = readAccess
        currentDate = now
        access = readAccess()
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.observe(NSWorkspace.willSleepNotification, for: self) { $0.willSleep() }
        workspace.observe(NSWorkspace.didWakeNotification, for: self) { $0.didWake() }
        workspace.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let bundleIdentifier = app?.bundleIdentifier
            MainActor.assumeIsolated {
                self?.activated(bundleIdentifier)
            }
        }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.removeExpired() }
        ScreenLock.shared.onChange { [weak self] in self?.lockChanged($0) }
        settingsTask = Task { [weak self] in
            let keys: [Defaults._AnyKey] = [.recordsClipboard, .cleansLinks, .clipboardLifetime]
            for await _ in Defaults.updates(keys, initial: false) {
                self?.settingsChanged()
            }
        }
        settingsChanged()
    }

    func turnOn() {
        Defaults[.recordsClipboard] = true
        Defaults[.cleansLinks] = true
        setPaused(false)
        settingsChanged()
    }

    func setPaused(_ paused: Bool) {
        guard paused != isPaused else { return }
        isPaused = paused
        Defaults[.clipboardPaused] = paused
        updateTimer()
    }

    func refreshAccess() {
        let newAccess = readAccess()
        if newAccess != access {
            access = newAccess
        }
        updateTimer()
    }

    private func settingsChanged() {
        let wasRecording = isRecording
        isRecording = Defaults[.recordsClipboard]
        if !isRecording {
            recorder.eraseHistory()
        } else if !wasRecording, timer != nil {
            recorder.skipCurrentCopy()
        }
        if !Defaults[.cleansLinks] {
            recorder.forgetLastCleaning()
            if !isRecording {
                setPaused(false)
            }
        }
        removeExpired()
        refreshAccess()
    }

    private func willSleep() {
        isAsleep = true
        updateTimer()
        armExpiry()
    }

    private func didWake() {
        isAsleep = false
        removeExpired()
        updateTimer()
    }

    private func lockChanged(_ isLocked: Bool) {
        if isLocked {
            updateTimer()
        } else {
            removeExpired()
            refreshAccess()
        }
    }

    private func activated(_ bundleIdentifier: String?) {
        guard timer != nil else { return }
        frontApps.activated(bundleIdentifier)
    }

    private var shouldCheck: Bool {
        (Defaults[.recordsClipboard] || Defaults[.cleansLinks]) && access != .blocked
            && isStarted && !isPaused && !isAsleep && !ScreenLock.shared.isLocked
    }

    private func updateTimer() {
        guard shouldCheck else {
            timer?.cancel()
            timer = nil
            return
        }
        guard timer == nil else { return }
        startOver()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(
            deadline: .now() + Self.checkInterval, repeating: Self.checkInterval, leeway: Self.checkLeeway
        )
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.check()
            }
        }
        self.timer = timer
        timer.resume()
    }

    private func startOver() {
        frontApps = FrontApps(current: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
        recorder.skipCurrentCopy()
        lastCheck = .now
    }

    private func check() {
        guard lastCheck.duration(to: .now) <= Self.longestGap else {
            startOver()
            return
        }
        lastCheck = .now
        guard recorder.hasNewCopy else {
            _ = takeFrontApps()
            armExpiry()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.settlingTime) { [weak self] in
            MainActor.assumeIsolated {
                self?.readNewCopy()
            }
        }
    }

    private func readNewCopy() {
        guard timer != nil, lastCheck.duration(to: .now) <= Self.longestSettling else { return }
        let (apps, appName) = takeFrontApps()
        let cleaned = recorder.check(options, appsInFront: apps, appName: appName, now: currentDate())
        armExpiry()
        if let cleaned, Defaults[.alertLinkCleaned] {
            lastTrackerCount = cleaned.removedCount
            NotchSlotController.shared.post(.linkCleaned())
        }
    }

    private func takeFrontApps() -> (Set<String>, name: String?) {
        let frontApp = NSWorkspace.shared.frontmostApplication
        frontApps.activated(frontApp?.bundleIdentifier)
        let apps = frontApps.takeSinceLastCheck()
        return (apps, apps.count == 1 ? frontApp?.localizedName : nil)
    }

    private var options: ClipboardOptions {
        ClipboardOptions(
            recordsHistory: isRecording && Defaults[.recordsClipboard],
            cleansLinks: Defaults[.cleansLinks],
            filter: ClipboardFilter(neverRecord: Defaults[.neverRecordApps], skipsSecrets: Defaults[.skipsSecrets])
        )
    }

    private func removeExpired() {
        recorder.removeExpired(at: currentDate(), lifetime: Defaults[.clipboardLifetime])
        armedExpiry = nil
        armExpiry()
    }

    private func armExpiry() {
        let expiry = isAsleep ? nil : recorder.nextExpiry(lifetime: Defaults[.clipboardLifetime])
        guard expiry == nil || expiry != armedExpiry else { return }
        expiryTask?.cancel()
        expiryTask = nil
        armedExpiry = expiry
        guard let expiry else { return }
        let delay = max(0, expiry.timeIntervalSince(currentDate()))
        expiryTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay), tolerance: .seconds(1))
            guard !Task.isCancelled else { return }
            self?.removeExpired()
        }
    }
}
