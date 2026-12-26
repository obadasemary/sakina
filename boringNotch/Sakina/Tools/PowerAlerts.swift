import Defaults
import Foundation
import Observation
import SakinaKit

@MainActor
@Observable
final class PowerAlerts {
    static let shared = PowerAlerts()

    private(set) var alert: BatteryAlerts.Alert?
    private(set) var percent = 0

    private let readPower: () -> PowerState
    @ObservationIgnored private var power = PowerState.unread
    @ObservationIgnored private var rules = BatteryAlerts()
    @ObservationIgnored private var isAlertPosted = false
    @ObservationIgnored private var isStarted = false

    init(readPower: @escaping () -> PowerState = { SystemReader().power() }) {
        self.readPower = readPower
    }

    static func moveOldSwitch() {
        let newKeys = [Defaults.Keys.alertCharger, .alertLowBattery, .alertFullyCharged]
        guard let domain = Bundle.main.bundleIdentifier,
              let switches = PowerAlertSwitches(
                  movedFrom: Defaults.Keys.showPowerStatusNotifications.name, to: newKeys.map(\.name),
                  in: .standard, domain: domain
              )
        else { return }
        Defaults[.alertCharger] = switches.charger
        Defaults[.alertLowBattery] = switches.low
        Defaults[.alertFullyCharged] = switches.full
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        _ = BatteryActivityManager.shared.addObserver { [weak self] _ in
            MainActor.assumeIsolated {
                self?.check()
            }
        }
        check()
    }

    func check() {
        power = readPower()
        guard case .battery(let percent, let isPluggedIn) = power else { return }
        if percent != self.percent {
            self.percent = percent
        }
        guard let alert = rules.update(percent: percent, isPluggedIn: isPluggedIn) else { return }
        switch alert {
        case .low where Defaults[.alertLowBattery]: post(alert, as: .lowBattery(at: .now))
        case .full where Defaults[.alertFullyCharged]: post(alert, as: .power())
        default: break
        }
    }

    func postStatus() {
        guard case .battery(_, let isPluggedIn) = power,
              BatteryStatusViewModel.shared.isPluggedIn == isPluggedIn,
              !isAlertCurrent(isPluggedIn: isPluggedIn)
        else { return }
        guard Defaults[.alertCharger] else {
            if isAlertPosted { withdraw() }
            return
        }
        post(nil, as: .power())
    }

    func withdraw() {
        isAlertPosted = false
        NotchSlotController.shared.withdraw(.power)
    }

    func ended() {
        isAlertPosted = false
    }

    private func isAlertCurrent(isPluggedIn: Bool) -> Bool {
        guard isAlertPosted, let alert else { return false }
        return isPluggedIn == (alert == .full)
    }

    private func post(_ alert: BatteryAlerts.Alert?, as request: NotchRequest) {
        self.alert = alert
        isAlertPosted = alert != nil
        NotchSlotController.shared.post(request)
    }
}
