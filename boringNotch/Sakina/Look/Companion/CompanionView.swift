import SakinaKit
import SwiftUI

struct CompanionView: View {
    private static let swayAnchor = UnitPoint(x: 0.5, y: 0.03)

    let shape: CompanionShape
    let light: LookColor
    let motion: CompanionMotion
    let mood: CompanionMood
    var movement: Companion.Movement?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isMoving = movement != nil && motion != .still && !reduceMotion
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isMoving)) { timeline in
            let step = isMoving ? movement.map { CompanionStep(movement: $0, at: timeline.date) } : nil
            CompanionDrawing(
                shape: shape, light: LookPalette(style: .night, color: light, sky: nil).accent,
                glow: mood.glow, strength: mood == .asleep ? 0.42 : 1,
                breath: motion == .breathe ? step?.breath ?? 1 : 1, flicker: step?.flicker ?? 0
            )
            .rotationEffect(.degrees(motion == .sway ? step?.sway ?? 0 : 0), anchor: Self.swayAnchor)
        }
        .aspectRatio(CompanionDrawing.size, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
    }
}

private struct CompanionStep {
    let sway: Double
    let breath: Double
    let flicker: Double

    init(movement: Companion.Movement, at now: Date) {
        let elapsed = max(0, now.timeIntervalSince(movement.start))
        let left = movement.end.map { max(0, $0.timeIntervalSince(now)) } ?? .infinity
        let strength = min(1, elapsed / 0.4, left / 0.6)
        func wave(_ period: Double) -> Double { sin(2 * .pi * elapsed / period) }
        sway = 5 * wave(3.6) * strength
        breath = 1 - 0.19 * (1 - cos(2 * .pi * elapsed / 4)) * strength
        flicker = wave(1.7) * strength
    }
}

private extension CompanionMood {
    var glow: Double {
        switch self {
        case .resting: 0.45
        case .beforePrayer: 1
        case .withDhikr: 0.8
        case .asleep: 0.1
        }
    }
}
