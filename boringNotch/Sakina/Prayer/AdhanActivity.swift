import SakinaKit
import SwiftUI

@MainActor
final class AdhanActivity: NotchActivityContent {
    let id = NotchActivityID.adhan

    func wings(in context: NotchContext) -> NotchWings? {
        guard let alert = AdhanController.shared.currentAlert else { return nil }
        return .sides(
            width: width(for: alert),
            gap: context.vm.alertGap,
            leading: AnyView(AdhanAlertLabel(alert: alert)),
            trailing: AnyView(AdhanAlertControls(alert: alert))
        )
    }

    func header(in context: NotchContext) -> AnyView? {
        AdhanController.shared.currentAlert.map { AnyView(AdhanHeaderView(alert: $0)) }
    }

    func shown() {
        AdhanController.shared.alertShown()
    }

    func ended(_ reason: NotchEndReason) {
        guard reason == .expired else { return }
        AdhanController.shared.alertExpired()
    }

    private func width(for alert: PrayerAlert) -> CGFloat {
        switch alert {
        case .adhan, .silent: 130
        case .lateNotice: 150
        }
    }
}
