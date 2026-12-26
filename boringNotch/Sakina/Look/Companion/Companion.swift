import AppKit
import Defaults
import Observation
import SakinaKit
import SwiftUI

@MainActor
@Observable
final class Companion {
    struct Movement: Equatable {
        let start: Date
        var end: Date?
    }

    static let shared = Companion(services: .shared)

    private static let movementSeconds = 3.0

    private(set) var mood: CompanionMood?
    private(set) var movement: Movement?

    @ObservationIgnored private let services: WorshipServices
    @ObservationIgnored private let show: @MainActor (Bool) -> Void
    @ObservationIgnored private var isDhikrShowing = false
    @ObservationIgnored private var isStarted = false
    @ObservationIgnored private var moodTask: Task<Void, Never>?
    @ObservationIgnored private var movementTask: Task<Void, Never>?
    @ObservationIgnored private var settingsTask: Task<Void, Never>?

    init(
        services: WorshipServices,
        show: @escaping @MainActor (Bool) -> Void = { isShowing in
            if isShowing {
                NotchSlotController.shared.post(.companion())
            } else {
                NotchSlotController.shared.withdraw(.companion)
            }
        }
    ) {
        self.services = services
        self.show = show
    }

    func start() {
        guard !isStarted else { return }
        update()
        isStarted = true
        DhikrReminder.shared.onShowing = { [weak self] isShowing in
            self?.dhikrChanged(isShowing)
        }
        NSWorkspace.shared.notificationCenter.observe(NSWorkspace.didWakeNotification, for: self) { $0.update() }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.update() }
        settingsTask = Task { [weak self] in
            for await _ in Defaults.updates(.companionPresence, initial: false) {
                self?.update()
            }
        }
        followPrayerTimes()
    }

    func dhikrChanged(_ isShowing: Bool) {
        guard isDhikrShowing != isShowing else { return }
        isDhikrShowing = isShowing
        update()
    }

    private func update() {
        let now = services.currentDate()
        let presence = Defaults[.companionPresence]
        let plan = CompanionPlan(day: presence == .never ? nil : services.clock.skyDay(at: now), presence: presence)
        change(to: plan.mood(at: now, isDhikrShowing: isDhikrShowing))
        moodTask?.cancel()
        moodTask = plan.nextChange(after: now).map { change in
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(change.timeIntervalSince(now)), tolerance: .milliseconds(100))
                guard !Task.isCancelled else { return }
                self?.update()
            }
        }
    }

    private func change(to newMood: CompanionMood?) {
        guard newMood != mood else { return }
        let wasShowing = mood != nil
        withAnimation(.smooth(duration: 0.6)) {
            mood = newMood
        }
        if isStarted {
            move(isEndless: newMood == .withDhikr, isShowing: newMood != nil)
        }
        if wasShowing != (newMood != nil) {
            show(newMood != nil)
        }
    }

    private func move(isEndless: Bool, isShowing: Bool) {
        movementTask?.cancel()
        movementTask = nil
        guard isShowing else {
            movement = nil
            return
        }
        let start = movement?.start ?? .now
        guard !isEndless else {
            movement = Movement(start: start, end: nil)
            return
        }
        movement = Movement(start: start, end: .now.addingTimeInterval(Self.movementSeconds))
        movementTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.movementSeconds))
            guard !Task.isCancelled else { return }
            self?.movement = nil
        }
    }

    private func followPrayerTimes() {
        withObservationTracking {
            _ = services.configuration
            _ = services.now
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.followPrayerTimes()
                self?.update()
            }
        }
    }
}
