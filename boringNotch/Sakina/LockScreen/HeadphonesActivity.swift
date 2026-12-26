import SakinaKit
import SwiftUI

@MainActor
final class HeadphonesActivity: NotchActivityContent {
    let id = NotchActivityID.headphones

    func wings(in context: NotchContext) -> NotchWings? {
        TimelyAlertWings(
            icon: "headphones", text: String(localized: "headphones.connected", defaultValue: "Connected")
        ) {
            EmptyView()
        }
        .sides(on: context.vm)
    }
}
