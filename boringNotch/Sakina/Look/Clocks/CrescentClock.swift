import SwiftUI

extension ClockPen {
    func drawCrescent() {
        moon(at: CGPoint(x: dialX, y: 48), radius: 34, day: clock.hijriDay)
        let month = [3, 7, 11, 15, 19, 23, 27]
        let nearest = month.indices.min { abs(month[$0] - clock.hijriDay) < abs(month[$1] - clock.hijriDay) }
        for (index, day) in month.enumerated() {
            let step = CGFloat(index - 3) * 13.5
            moon(
                at: CGPoint(x: dialX + (clock.isRTL ? -step : step), y: 102), radius: index == nearest ? 5.5 : 4.5,
                day: day, opacity: index == nearest ? 1 : 0.6
            )
        }
        text(clock.hijriDayText, x: sideX, y: 48, size: 44, reading, weight: .light, role: .accent, width: 88)
        text(clock.hijriMonthYear, x: sideX, y: 70, size: 13, reading, weight: .semibold, width: 88)
        text(clock.timeWithPeriod, x: sideX, y: 104, size: 14, reading, role: .secondary, width: 88)
    }
}
