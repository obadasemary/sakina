import AppKit
import Defaults
import KeyboardShortcuts
import Observation
import SakinaKit
import SwiftUI

@MainActor
@Observable
final class PlannerServices {
    static let shared: PlannerServices = {
        let folder = URL.applicationSupportDirectory.appending(path: "Sakina")
        let file = folder.appending(path: "Planner.store")
        #if DEBUG
        let clock = LaunchClock.shared
        let debugFile = folder.appending(path: "Planner-now.store")
        return PlannerServices(
            store: PlannerStore(url: clock == nil ? file : debugFile), now: { clock?.date(at: .now) ?? .now }
        )
        #else
        return PlannerServices(store: PlannerStore(url: file))
        #endif
    }()

    let store: PlannerStore
    private(set) var now: Date
    private(set) var alert: TaskAlert?

    private var timeZone = TimeZone.current
    private let currentDate: () -> Date
    @ObservationIgnored private var alertPlanner = TaskAlertPlanner()
    @ObservationIgnored private var postedAlert: TaskAlert.ID?
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var isAsleep = false
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    @ObservationIgnored private var settingsTask: Task<Void, Never>?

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

    var nextMinute: Date {
        let seconds = now.timeIntervalSinceReferenceDate
        return Date(timeIntervalSinceReferenceDate: (seconds / 60).rounded(.down) * 60 + 60)
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.observe(NSWorkspace.willSleepNotification, for: self) { $0.willSleep() }
        workspace.observe(NSWorkspace.didWakeNotification, for: self) { $0.didWake() }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.update() }
        NotificationCenter.default.observe(.NSSystemTimeZoneDidChange, for: self) {
            TimeZone.ReferenceType.resetSystemTimeZone()
            $0.update()
        }
        KeyboardShortcuts.onKeyDown(for: .newTask) { [weak self] in
            guard let self else { return }
            TaskEntryPanel.show(draft(), on: nil)
        }
        settingsTask = Task { [weak self] in
            for await _ in Defaults.updates(.taskAlert, initial: false) {
                self?.update()
            }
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
        change(task.id) { $0.save(task) }
    }

    func delete(_ id: UUID) {
        change(id) { $0.delete(id) }
    }

    func setDone(_ isDone: Bool, _ id: UUID) {
        change(id) { $0.setDone(isDone, id) }
    }

    func alertShown() -> TaskAlert? {
        let shown = alert?.id
        update()
        return alert?.id == shown ? alert : nil
    }

    func alertWaitedTooLong() {
        postedAlert = nil
        update()
    }

    func finishAlert(_ id: TaskAlert.ID) {
        update()
        guard alert?.id == id else { return }
        alertPlanner.finishCurrent(at: now)
        updateNotch()
    }

    private func willSleep() {
        isAsleep = true
        wakeTask?.cancel()
        updateNotch()
    }

    private func didWake() {
        isAsleep = false
        TimeZone.ReferenceType.resetSystemTimeZone()
        update()
    }

    private func change(_ id: UUID, _ edit: (PlannerStore) -> Void) {
        update()
        edit(store)
        alertPlanner.noteEdit(of: id, to: store.task(id))
        update()
    }

    private func update() {
        refresh()
        guard !isAsleep else { return }
        alertPlanner.update(store.tasksThatCanRun(on: today), isOn: Defaults[.taskAlert], at: now, in: calendar)
        wakeTask?.cancel()
        let delay = alertPlanner.nextWake(after: now, in: calendar).timeIntervalSince(now)
        wakeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay), tolerance: .milliseconds(100))
            guard !Task.isCancelled else { return }
            self?.update()
        }
        updateNotch()
    }

    private func updateNotch() {
        let current = isAsleep ? nil : alertPlanner.current
        if alert != current {
            withAnimation(NotchMotion.animation(.smooth)) {
                alert = current
            }
        }
        guard postedAlert != current?.id else { return }
        postedAlert = current?.id
        if let current {
            let timeLeft = current.end.timeIntervalSince(now)
            NotchSlotController.shared.post(.taskStart(until: .now.addingTimeInterval(timeLeft)))
        } else {
            NotchSlotController.shared.withdraw(.taskStart)
        }
    }
}

extension PrayerTimeText {
    func range(from start: Date, to end: Date) -> String {
        "\(shortTime(start)) – \(shortTime(end))"
    }
}
