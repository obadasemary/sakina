import Defaults
import SakinaKit
import SwiftUI

struct CompanionSettingsSection: View {
    @Default(.companionShape) private var chosenShape
    @Default(.companionLight) private var light
    @Default(.companionMotion) private var motion
    @Default(.companionPresence) private var presence

    @State private var movement: Companion.Movement?

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Companion")
                Text("A small light in the closed notch. It brightens before each prayer and dims at night.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 12) {
                    ForEach(CompanionShape.allCases, id: \.self) { shape in
                        LookChoice(title: shape.title, isChosen: shape == chosenShape) {
                            chosenShape = shape
                        } preview: {
                            preview(of: shape)
                        }
                    }
                }
            }
            Picker("Its light", selection: $light) {
                ForEach(LookColor.allCases.filter { $0 != .sky }, id: \.self) { light in
                    Text(light.title).tag(light)
                }
            }
            Picker("Its movement", selection: $motion) {
                ForEach(CompanionMotion.allCases, id: \.self) { motion in
                    Text(motion.title).tag(motion)
                }
            }
            Picker("Appears", selection: $presence) {
                ForEach(CompanionPresence.allCases, id: \.self) { presence in
                    Text(presence.title).tag(presence)
                }
            }
        }
        .task(id: motion) {
            movement = Companion.Movement(start: .now, end: .now.addingTimeInterval(3))
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            movement = nil
        }
    }

    private func preview(of shape: CompanionShape) -> some View {
        CompanionView(
            shape: shape, light: light, motion: motion, mood: .withDhikr,
            movement: shape == chosenShape ? movement : nil
        )
        .frame(height: 56)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(.black)
        .accessibilityHidden(true)
    }
}

private extension CompanionShape {
    var title: String {
        switch self {
        case .lantern: String(localized: "companion.lantern", defaultValue: "Lantern")
        case .crescent: String(localized: "companion.crescent", defaultValue: "Crescent")
        case .star: String(localized: "companion.star", defaultValue: "Star")
        case .palm: String(localized: "companion.palm", defaultValue: "Palm")
        }
    }
}

private extension CompanionMotion {
    var title: String {
        switch self {
        case .sway: String(localized: "companion.sway", defaultValue: "Sway")
        case .breathe: String(localized: "companion.breathe", defaultValue: "Breathe")
        case .still: String(localized: "companion.still", defaultValue: "Still")
        }
    }
}

private extension CompanionPresence {
    var title: String {
        switch self {
        case .always: String(localized: "companion.always", defaultValue: "Always")
        case .whenNeeded: String(localized: "companion.whenNeeded", defaultValue: "Before prayer and with dhikr")
        case .never: String(localized: "companion.never", defaultValue: "Never")
        }
    }
}
