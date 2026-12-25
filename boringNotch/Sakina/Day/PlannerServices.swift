import AppKit
import KeyboardShortcuts
import Observation
import SakinaKit

@MainActor
@Observable
final class PlannerServices {
    static let shared: PlannerServices = {
        let folder = URL.applicationSupportDirectory.appending(path: "Sakina")
        let file = folder.appending(path: "Planner.store")
        #if DEBUG
        let clock = LaunchClock.shared
        let debugFile = folder.appending(path: "Planner-now.store")
        let services = PlannerServices(
            store: PlannerStore(url: clock == nil ? file : debugFile), now: { clock?.date(at: .now) ?? .now }
        )
        #else
        let services = PlannerServices(store: PlannerStore(url: file))
        #endif
        services.start()
        return services
    }()

    let store: PlannerStore
    private(set) var now: Date

    private var timeZone = TimeZone.current
    private let currentDate: () -> Date
    @ObservationIgnored private var alertPlanner = TaskAlertPlanner()
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var wakeTask: Task<Void, Never>?

    init(store: PlannerStore, now: @escaping () -> Date = { .now }) {
        self.store = store
        currentDate = now
        self.now = now()
    }

    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    var timeText: PrayerTimeText {
        PrayerTimeText(language: CityCatalog.language, region: .current, timeZone: timeZone)
    }

    var today: CivilDay {
        CivilDay(of: now, in: calendar)
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        NSWorkspace.shared.notificationCenter.observe(NSWorkspace.didWakeNotification, for: self) { $0.update() }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.update() }
        NotificationCenter.default.observe(.NSSystemTimeZoneDidChange, for: self) {
            TimeZone.ReferenceType.resetSystemTimeZone()
            $0.update()
        }
        KeyboardShortcuts.onKeyDown(for: .newTask) { [weak self] in
            guard let self else { return }
            TaskEntryPanel.show(draft(), on: nil)
        }
        update()
    }

    func refresh() {
        now = currentDate()
        timeZone = .current
    }

    func wait(until date: Date) async throws {
        while case let delay = date.timeIntervalSince(currentDate()), delay > 0 {
            try await Task.sleep(for: .seconds(delay))
        }
    }

    func draft(on day: CivilDay? = nil) -> TaskDraft {
        refresh()
        return TaskDraft(on: day ?? today, at: now, in: calendar)
    }

    func save(_ task: PlannedTask) {
        change { $0.save(task) }
    }

    func delete(_ id: UUID) {
        change { $0.delete(id) }
    }

    func setDone(_ isDone: Bool, _ id: UUID) {
        change { $0.setDone(isDone, id) }
    }

    private func change(_ edit: (PlannerStore) -> Void) {
        update()
        edit(store)
        update()
    }

    private func update() {
        refresh()
        let tasks = store.tasks(on: today.adding(-1)) + store.tasks(on: today)
        alertPlanner.update(tasks, isOn: true, at: now, in: calendar)
        wakeTask?.cancel()
        let delay = alertPlanner.nextWake(after: now, in: calendar).timeIntervalSince(now)
        wakeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay), tolerance: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.update()
        }
    }
}
