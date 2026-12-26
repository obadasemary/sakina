import AppKit
import Defaults
import Observation
import SakinaKit
import SwiftUI

@MainActor
@Observable
final class LookState {
    static let shared = LookState(
        services: .shared, reducesTransparency: { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    )

    private(set) var skyDay: SkyDay?
    private(set) var now: Date
    private(set) var palette = LookPalette.night
    private(set) var isSolid: Bool

    private let services: WorshipServices
    private let reducesTransparency: () -> Bool
    @ObservationIgnored private var configuration: PrayerConfiguration?
    @ObservationIgnored private var openNotches: Set<ObjectIdentifier> = []
    @ObservationIgnored private var minuteTask: Task<Void, Never>?
    @ObservationIgnored private var settingsTask: Task<Void, Never>?

    init(services: WorshipServices, reducesTransparency: @escaping () -> Bool) {
        self.services = services
        self.reducesTransparency = reducesTransparency
        now = services.currentDate()
        isSolid = reducesTransparency()
        NSWorkspace.shared.notificationCenter.observe(
            NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, for: self
        ) { $0.refreshSmoothly() }
        NSWorkspace.shared.notificationCenter.observe(NSWorkspace.didWakeNotification, for: self) {
            $0.refreshIfOpen()
        }
        NotificationCenter.default.observe(.NSSystemClockDidChange, for: self) { $0.refreshIfOpen() }
        settingsTask = Task { [weak self] in
            for await _ in Defaults.updates([.islandStyle, .lookColor], initial: false) {
                self?.refreshSmoothly()
            }
        }
        followConfiguration()
    }

    var sky: SkyColors? {
        skyDay?.colors(at: now)
    }

    func setOpen(_ isOpen: Bool, notch: ObjectIdentifier) {
        if isOpen {
            openNotches.insert(notch)
            refresh()
        } else {
            openNotches.remove(notch)
        }
        if openNotches.isEmpty {
            minuteTask?.cancel()
            minuteTask = nil
        } else if minuteTask == nil {
            minuteTask = Task { [weak self] in
                while let wait = self?.timeToNextMinute {
                    try? await Task.sleep(for: .seconds(wait), tolerance: .milliseconds(100))
                    guard !Task.isCancelled else { return }
                    self?.refresh()
                }
            }
        }
    }

    func refresh() {
        let date = services.currentDate()
        if skyDay?.contains(date) != true || configuration != services.configuration {
            configuration = services.configuration
            skyDay = services.clock.skyDay(at: date)
        }
        now = date
        let current = LookPalette(style: Defaults[.islandStyle], color: Defaults[.lookColor], sky: sky)
        if palette != current {
            palette = current
        }
        if isSolid != reducesTransparency() {
            isSolid.toggle()
        }
    }

    private var timeToNextMinute: TimeInterval {
        60 - services.currentDate().timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
    }

    private func refreshIfOpen() {
        guard !openNotches.isEmpty else { return }
        refreshSmoothly()
    }

    private func refreshSmoothly() {
        withAnimation(NotchMotion.animation(.smooth)) {
            refresh()
        }
    }

    private func followConfiguration() {
        withObservationTracking {
            _ = services.configuration
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.followConfiguration()
            }
        }
        refresh()
    }
}
