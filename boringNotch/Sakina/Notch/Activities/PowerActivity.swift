import SakinaKit
import SwiftUI

@MainActor
final class PowerActivity: NotchActivityContent {
    let id = NotchActivityID.power
    private let battery = BatteryStatusViewModel.shared

    func wings(in context: NotchContext) -> NotchWings? {
        guard context.vm.effectiveClosedNotchHeight > 0 else { return nil }
        return .sides(
            width: nil,
            gap: context.vm.closedNotchSize.width + 10,
            leading: AnyView(PowerStatus(battery: battery)),
            trailing: AnyView(PowerLevel(battery: battery))
        )
    }

    func ended(_ reason: NotchEndReason) {
        PowerAlerts.shared.ended()
    }
}

private struct PowerStatus: View {
    @ObservedObject var battery: BatteryStatusViewModel

    var body: some View {
        status
            .font(.subheadline)
            .foregroundStyle(.white)
            .lineLimit(1)
    }

    private var status: Text {
        switch PowerAlerts.shared.alert {
        case .low: Text("Low battery")
        case .full: Text("Fully charged")
        case nil: Text(battery.statusText)
        }
    }
}

private struct PowerLevel: View {
    @ObservedObject var battery: BatteryStatusViewModel

    var body: some View {
        let alerts = PowerAlerts.shared
        let isAlert = alerts.alert != nil
        let isPluggedIn = isAlert ? alerts.alert == .full : battery.isPluggedIn
        BoringBatteryView(
            batteryWidth: 30,
            isCharging: battery.isCharging && isPluggedIn,
            isInLowPowerMode: battery.isInLowPowerMode,
            isPluggedIn: isPluggedIn,
            levelBattery: isAlert ? Float(alerts.percent) : battery.levelBattery,
            isForNotification: true
        )
        .frame(width: 76, alignment: .trailing)
    }
}
