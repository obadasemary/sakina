import SwiftUI

extension ClockPen {
    func drawWater() {
        let left = dialX - 27
        let right = dialX + 27
        let full: CGFloat = 78
        let level = 103 - full * CGFloat(clock.minuteValue) / 60
        let glass = Path { path in
            path.move(to: CGPoint(x: left, y: 20))
            path.addLine(to: CGPoint(x: left, y: 92))
            path.addQuadCurve(to: CGPoint(x: left + 13, y: 105), control: CGPoint(x: left, y: 105))
            path.addLine(to: CGPoint(x: right - 13, y: 105))
            path.addQuadCurve(to: CGPoint(x: right, y: 92), control: CGPoint(x: right, y: 105))
            path.addLine(to: CGPoint(x: right, y: 20))
        }
        fill(glass, .ink, opacity: 0.07)
        let water = Path { path in
            path.move(to: CGPoint(x: left - 3, y: level))
            for wave in 0..<4 {
                let start = left - 3 + CGFloat(wave) * 15
                path.addQuadCurve(
                    to: CGPoint(x: start + 15, y: level),
                    control: CGPoint(x: start + 7.5, y: level + (wave.isMultiple(of: 2) ? -4 : 4))
                )
            }
            path.addLine(to: CGPoint(x: right + 3, y: 110))
            path.addLine(to: CGPoint(x: left - 3, y: 110))
            path.closeSubpath()
        }
        var inside = canvas
        inside.clip(to: glass)
        inside.fill(water, with: .color(look.color(.accent).opacity(0.85)))
        stroke(glass, .secondary, 1.6)
        fill(
            Path { path in
                path.move(to: CGPoint(x: dialX, y: 6))
                path.addCurve(
                    to: CGPoint(x: dialX + 4, y: 14), control1: CGPoint(x: dialX + 3, y: 11),
                    control2: CGPoint(x: dialX + 4, y: 12)
                )
                path.addArc(
                    center: CGPoint(x: dialX, y: 14), radius: 4, startAngle: .zero, endAngle: .degrees(180),
                    clockwise: false
                )
                path.addCurve(
                    to: CGPoint(x: dialX, y: 6), control1: CGPoint(x: dialX - 4, y: 12),
                    control2: CGPoint(x: dialX - 3, y: 11)
                )
            },
            .accent
        )
        for quarter in 1..<4 {
            let y = 103 - full * CGFloat(quarter) / 4
            line(CGPoint(x: dialX + 20, y: y), CGPoint(x: right, y: y), .ink, 1.3)
        }
        let day = clock.period.map { "\($0) · \(clock.weekday)" } ?? clock.weekday
        sideText([(clock.time, 54, .ink), (day, 75, .secondary), (clock.hijri, 93, .accent)], size: 30)
    }
}
