import SwiftUI

extension ClockPen {
    func drawMashrabiya() {
        let left: CGFloat = clock.isRTL ? 14 : 96
        for cell in 0..<60 {
            let column = clock.isRTL ? 9 - cell % 10 : cell % 10
            let center = CGPoint(x: left + 5.5 + CGFloat(column) * 10.4, y: 24 + CGFloat(cell / 10) * 12.6)
            let shape = Path { path in
                path.move(to: CGPoint(x: center.x, y: center.y - 5.3))
                path.addLine(to: CGPoint(x: center.x + 4.6, y: center.y))
                path.addLine(to: CGPoint(x: center.x, y: center.y + 5.3))
                path.addLine(to: CGPoint(x: center.x - 4.6, y: center.y))
                path.closeSubpath()
            }
            let isPassed = cell < clock.minuteValue
            if isPassed {
                fill(shape, .accent)
            }
            stroke(shape, isPassed ? .accent : .line, 1)
        }
        let center: CGFloat = clock.isRTL ? 164 : 50
        text(clock.hour, x: center, y: 68, size: 58, .center, weight: .light, width: 78)
        let minute = clock.period.map { "\(clock.minute) \($0)" } ?? clock.minute
        text(minute, x: center, y: 85, size: 14, .center, role: .secondary, width: 78)
        text(clock.hijri, x: trailingX, y: 108, size: 12, trailing, role: .accent)
    }
}
