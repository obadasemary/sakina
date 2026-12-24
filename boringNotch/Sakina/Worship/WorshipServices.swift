import AppKit
import Defaults
import Observation
import SakinaKit

@MainActor
@Observable
final class WorshipServices {
    static let shared: WorshipServices = {
        let file = URL.applicationSupportDirectory.appending(path: "Sakina/Worship.store")
        let services = WorshipServices(store: WorshipStore(url: file))
        services.start()
        return services
    }()

    let store: WorshipStore
    let currentDate: () -> Date
    private(set) var now: Date
    private(set) var configuration: PrayerConfiguration?

    private let currentConfiguration: @MainActor () -> PrayerConfiguration?
    @ObservationIgnored private var changeTask: Task<Void, Never>?
    @ObservationIgnored private var preferencesTask: Task<Void, Never>?

    init(
        store: WorshipStore,
        configuration: @escaping @MainActor () -> PrayerConfiguration? = { PrayerConfiguration.current },
        now: @escaping () -> Date = { .now }
    ) {
        self.store = store
        currentConfiguration = configuration
        currentDate = now
        self.configuration = configuration()
        self.now = now()
    }

    var clock: WorshipClock {
        WorshipClock(scheduler: configuration?.scheduler, timeZone: configuration?.timeZone ?? .current)
    }

    var today: WorshipDay {
        clock.day(at: now)
    }

    var timeText: PrayerTimeText {
        configuration?.timeText
            ?? PrayerTimeText(language: CityCatalog.language, region: .current, timeZone: .current)
    }

    func start() {
        guard changeTask == nil else { return }
        updateAfter(NSWorkspace.didWakeNotification, in: NSWorkspace.shared.notificationCenter)
        updateAfter(.NSSystemClockDidChange, in: .default)
        observeLocation()
        preferencesTask = Task { [weak self] in
            for await _ in Defaults.updates(.prayerPreferences, initial: false) {
                self?.update()
            }
        }
        update()
    }

    func toggle(_ prayer: SakinaPrayer, on day: WorshipDay) {
        refresh()
        guard clock.isOpen(prayer, on: day, at: now) else { return }
        store.toggle(prayer, on: day)
    }

    func toggle(_ sunnah: SunnahPrayer) {
        refresh()
        store.toggle(sunnah, on: today)
    }

    func toggle(extra id: UUID) {
        refresh()
        store.toggle(extra: id, on: today)
    }

    func addQuranPage() {
        changeQuranPages { $0.add() }
    }

    func undoQuranPage() {
        changeQuranPages { $0.undo() }
    }

    private func changeQuranPages(_ change: (inout QuranProgress) -> Void) {
        refresh()
        let day = today
        let before = QuranProgress(
            pagesToday: store.summary(of: day).quranPages, currentPage: Defaults[.quranCurrentPage]
        )
        var after = before
        change(&after)
        guard after != before else { return }
        store.setQuranPages(after.pagesToday, on: day)
        guard store.summary(of: day).quranPages == after.pagesToday else { return }
        Defaults[.quranCurrentPage] = after.currentPage
    }

    private func updateAfter(_ name: Notification.Name, in center: NotificationCenter) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.update()
            }
        }
    }

    private func observeLocation() {
        withObservationTracking {
            _ = PrayerLocationProvider.shared.revision
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observeLocation()
                self?.update()
            }
        }
    }

    private func refresh() {
        configuration = currentConfiguration()
        now = currentDate()
    }

    private func update() {
        refresh()
        changeTask?.cancel()
        let delay = clock.nextChange(after: now).timeIntervalSince(now)
        changeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay), tolerance: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.update()
        }
    }
}
