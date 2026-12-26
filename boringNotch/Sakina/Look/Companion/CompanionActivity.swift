import Defaults
import SakinaKit
import SwiftUI

@MainActor
final class CompanionActivity: NotchActivityContent {
    let id = NotchActivityID.companion

    func wings(in context: NotchContext) -> NotchWings? {
        let side = max(0, context.vm.effectiveClosedNotchHeight - 12)
        return .sides(
            width: side,
            gap: context.vm.closedNotchSize.width + 10,
            leading: AnyView(NotchCompanion(side: side)),
            trailing: AnyView(Color.clear.frame(width: side, height: side))
        )
    }
}

private struct NotchCompanion: View {
    let side: CGFloat

    @Default(.companionShape) private var shape
    @Default(.companionLight) private var light
    @Default(.companionMotion) private var motion

    var body: some View {
        let companion = Companion.shared
        CompanionView(
            shape: shape, light: light, motion: motion, mood: companion.mood ?? .resting, movement: companion.movement
        )
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}
