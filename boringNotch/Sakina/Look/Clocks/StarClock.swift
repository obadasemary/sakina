import SakinaKit
import SwiftUI

extension ClockPen {
    func drawStar() {
        let center = CGPoint(x: dialX, y: Self.dialCenterY)
        let star = Path.khatam(at: center, radius: 49)
        fill(star, .accent, opacity: 0.16)
        stroke(star, .accent, 1.3)
        for hour in 0..<12 {
            fill(.circle(center.away(31, degrees: Double(hour) * 30), hour % 3 == 0 ? 2.2 : 1.2), .secondary)
        }
        let hands = ClockGeometry.hands(hour: clock.hourValue, minute: clock.minuteValue)
        line(center, center.away(17, degrees: hands.hour), .ink, 4)
        line(center, center.away(27, degrees: hands.minute), .ink, 2.4)
        fill(.circle(center, 3), .accent)
        sideText([(clock.weekday, 50, .ink), (clock.gregorian, 70, .secondary), (clock.hijri, 89, .accent)], size: 19)
    }
}
