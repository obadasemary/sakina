import SakinaKit
import SwiftUI

extension ClockPen {
    func drawBeads() {
        let beads = ClockGeometry.beads(hour: clock.hourValue, minute: clock.minuteValue)
        var string = Path()
        string.move(to: CGPoint(x: 6, y: 14))
        string.addQuadCurve(to: CGPoint(x: 209, y: 14), control: CGPoint(x: 107, y: 84))
        stroke(string, .line, 1.5)
        for bead in 0..<12 {
            let center = place((Double(bead) + 0.5) / 12)
            guard bead == beads.done else {
                erase(.circle(center, 6.3))
                fill(.circle(center, 6.3), bead < beads.done ? .accent : .fill(.control))
                continue
            }
            erase(.circle(center, 10.5))
            stroke(.circle(center, 9), .fill(.control), 3)
            if beads.current > 0 {
                stroke(.arc(center, 9, from: 0, to: beads.current * 360), .accent, 3)
            }
            fill(.circle(center, 3.4), .accent)
        }
        text(clock.timeWithPeriod, x: 107, y: 87, size: 25, .center, weight: .semibold)
        text(clock.hijri, x: 107, y: 106, size: 12, .center, role: .secondary)
    }

    private func place(_ share: Double) -> CGPoint {
        let share = clock.isRTL ? 1 - share : share
        let rest = 1 - share
        return CGPoint(
            x: 6 * rest * rest + 214 * share * rest + 209 * share * share,
            y: 14 * rest * rest + 168 * share * rest + 14 * share * share
        )
    }
}
