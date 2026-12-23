import AppKit
import AVFoundation
import Combine
import Defaults
import Observation
import SakinaKit

@MainActor
@Observable
final class AdhanController: NSObject, AVAudioPlayerDelegate {
    static let shared = AdhanController()
    static let lateNoticeDuration: Duration = .seconds(30)

    private var queue = PrayerAlertQueue()

    @ObservationIgnored private var planner: PrayerAlertPlanner?
    @ObservationIgnored private var timer: DispatchSourceTimer?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var silentAdhanTask: Task<Void, Never>?
    @ObservationIgnored private var interruption: PlaybackInterruption?
    @ObservationIgnored private var pausedPlayer: NSRunningApplication?
    @ObservationIgnored private var playbackObserver: AnyCancellable?
    @ObservationIgnored private var settingsTask: Task<Void, Never>?

    private static let retryInterval: TimeInterval = 6 * 60 * 60

    #if DEBUG
    private let isMuted = ProcessInfo.processInfo.arguments.contains("--mute-adhan")
    #else
    private let isMuted = false
    #endif

    override private init() {
        super.init()
    }

    var currentAlert: PrayerAlert? {
        queue.current
    }

    func start() {
        guard planner == nil else { return }
        planner = PrayerAlertPlanner(scheduler: PrayerConfiguration.current?.scheduler, now: .now)
        observeSystem()
        observeLocation()
        settingsTask = Task { [weak self] in
            for await _ in Defaults.updates(.prayerSettings, initial: false) {
                self?.reschedule()
            }
        }
        arm()

        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--test-adhan") {
            testAdhan(after: .seconds(10))
        }
        #endif
    }

    func playNow(_ prayer: SakinaPrayer) {
        present([.adhan(PrayerEvent(prayer: prayer, time: .now))])
    }

    func dismiss(_ alert: PrayerAlert) {
        guard alert == queue.current else { return }
        switch alert {
        case .adhan:
            endAdhan(resumesPlayback: true)
        case .lateNotice:
            queue.dismissCurrent()
            updateNotch()
        }
    }

    func meterLevel() -> Double {
        guard let player, player.isPlaying else { return 0 }
        player.updateMeters()
        let decibels = Double(player.averagePower(forChannel: 0))
        return min(max((decibels + 45) / 45, 0), 1)
    }

    #if DEBUG
    func testAdhan(after delay: Duration) {
        Task {
            try? await Task.sleep(for: delay)
            playNow(PrayerConfiguration.current?.scheduler.current(at: .now)?.prayer ?? .dhuhr)
        }
    }
    #endif

    private func observeSystem() {
        let workspace = NSWorkspace.shared.notificationCenter
        observe(NSWorkspace.willSleepNotification, in: workspace) { $0.willSleep() }
        observe(NSWorkspace.didWakeNotification, in: workspace) { $0.handle { $0.wake(at: $1) } }
        observe(.NSSystemClockDidChange, in: .default) { $0.handle { $0.clockChanged(at: $1) } }
    }

    private func observe(
        _ name: Notification.Name,
        in center: NotificationCenter,
        perform action: @escaping @Sendable @MainActor (AdhanController) -> Void
    ) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                action(self)
            }
        }
    }

    private func observeLocation() {
        withObservationTracking {
            _ = PrayerLocationProvider.shared.revision
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observeLocation()
                self?.reschedule()
            }
        }
    }

    private func reschedule() {
        let scheduler = PrayerConfiguration.current?.scheduler
        handle { $0.reschedule(scheduler, at: $1) }
    }

    private func willSleep() {
        planner?.sleep()
        arm()
        if case .adhan = queue.current {
            endAdhan(resumesPlayback: false)
        }
    }

    private func handle(_ trigger: (inout PrayerAlertPlanner, Date) -> [PrayerAlert]) {
        guard var planner else { return }
        let alerts = trigger(&planner, .now)
        self.planner = planner
        present(alerts)
        arm()
    }

    private func arm() {
        timer?.cancel()
        timer = nil
        guard let planner else { return }
        let now = Date.now
        let delay = planner.nextFireDate(after: now)?.timeIntervalSince(now) ?? Self.retryInterval
        let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        timer.schedule(wallDeadline: .now() + delay, leeway: .milliseconds(100))
        timer.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.handle { $0.timerFired(at: $1) }
            }
        }
        timer.resume()
        self.timer = timer
    }

    private func present(_ alerts: [PrayerAlert]) {
        for alert in alerts {
            queue.add(alert)
            switch alert {
            case .adhan(let event):
                beginAdhan(event)
            case .lateNotice(let event):
                NSLog("Late notice queued: \(event.prayer.rawValue)")
            }
        }
        updateNotch()
    }

    private func updateNotch() {
        BoringViewCoordinator.shared.setAdhanShowing(queue.current != nil)
    }

    private func beginAdhan(_ event: PrayerEvent) {
        if interruption == nil {
            pausePlayback()
        }
        player?.stop()
        silentAdhanTask?.cancel()
        player = makePlayer()
        NSLog("Adhan started: \(event.prayer.rawValue), muted: \(isMuted), file: \(player?.url?.lastPathComponent ?? "none")")
        if player == nil {
            silentAdhanTask = Task { [weak self] in
                try? await Task.sleep(for: Self.lateNoticeDuration)
                guard !Task.isCancelled else { return }
                self?.endAdhan(resumesPlayback: true)
            }
        }
    }

    private func makePlayer() -> AVAudioPlayer? {
        let systemSound = URL(fileURLWithPath: "/System/Library/Sounds/Glass.aiff")
        let bundled = Bundle.main.url(forResource: "adhan", withExtension: "mp3")
        for url in [bundled, systemSound].compactMap({ $0 }) {
            guard let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.delegate = self
            player.isMeteringEnabled = true
            player.volume = isMuted ? 0 : 1
            player.numberOfLoops = url == systemSound ? 4 : 0
            if player.play() { return player }
        }
        return nil
    }

    private func pausePlayback() {
        let music = MusicManager.shared
        let wasPlaying = music.isPlaying && !isMuted
        interruption = PlaybackInterruption(wasPlaying: wasPlaying)
        playbackObserver = music.$isPlaying.dropFirst().sink { [weak self] isPlaying in
            MainActor.assumeIsolated {
                self?.interruption?.playbackChanged(isPlaying: isPlaying)
            }
        }
        if wasPlaying {
            pausedPlayer = music.bundleIdentifier.flatMap {
                NSRunningApplication.runningApplications(withBundleIdentifier: $0).first
            }
            music.pause()
        }
    }

    private func endAdhan(resumesPlayback: Bool) {
        silentAdhanTask?.cancel()
        player?.stop()
        player = nil
        playbackObserver = nil
        let playerHasQuit = pausedPlayer?.isTerminated == true
        if resumesPlayback, interruption?.shouldResume(playerHasQuit: playerHasQuit) == true {
            MusicManager.shared.play()
        }
        interruption = nil
        pausedPlayer = nil
        queue.dismissCurrent()
        updateNotch()
        NSLog("Adhan ended")
    }

    private func playerDidStop(_ id: ObjectIdentifier) {
        guard let player, ObjectIdentifier(player) == id else { return }
        endAdhan(resumesPlayback: true)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in
            self.playerDidStop(id)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        let id = ObjectIdentifier(player)
        Task { @MainActor in
            self.playerDidStop(id)
        }
    }
}
