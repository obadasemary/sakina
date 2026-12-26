import SakinaKit
import SwiftUI

extension KeepAwake {
    static let icon = "mug.fill"
}

@MainActor
final class KeepAwakeActivity: NotchActivityContent {
    let id = NotchActivityID.keepAwake

    func wings(in context: NotchContext) -> NotchWings? {
        .sides(
            width: 30,
            gap: context.vm.closedNotchSize.width + 10,
            leading: AnyView(KeepAwakeMark()),
            trailing: AnyView(Color.clear)
        )
    }
}

@MainActor
final class KeepAwakeEndedActivity: NotchActivityContent {
    let id = NotchActivityID.keepAwakeEnded

    func wings(in context: NotchContext) -> NotchWings? {
        TimelyAlertWings(
            icon: KeepAwake.icon, tint: .prayerGold, text: String(localized: "Keep awake ended"), width: 145
        ) {
            EmptyView()
        }
        .sides(on: context.vm)
    }
}

private struct KeepAwakeMark: View {
    var body: some View {
        Image(systemName: KeepAwake.icon)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(Color.prayerGold)
            .padding(.leading, 8)
            .accessibilityLabel("Mac stays awake")
    }
}
