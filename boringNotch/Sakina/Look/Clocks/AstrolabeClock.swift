import SakinaKit
import SwiftUI

extension ClockPen {
    func drawAstrolabe() {
        guard let day = clock.day else { return }
        let center = CGPoint(x: dialX, y: Self.dialCenterY)
        for (start, end) in windows(of: day) {
            let isNow = start <= clock.now && clock.now < end
            let from = clock.angle(of: start)
            let to = clock.angle(of: end)
            let span = to < from ? to + 360 : to
            stroke(.arc(center, 47, from: from + 2, to: max(span - 2, from + 3)), isNow ? .accent : .line, isNow ? 5 : 3)
        }
        for hour in 0..<24 {
            let isQuarter = hour % 6 == 0
            let angle = Double(hour) * 15
            line(
                center.away(isQuarter ? 35 : 38, degrees: angle), center.away(41, degrees: angle), .secondary,
                isQuarter ? 1.6 : 0.8
            )
        }
        let angle = ClockGeometry.dayAngle(hour: clock.hourValue, minute: clock.minuteValue)
        stroke(.circle(center.away(9, degrees: angle), 21), .secondary, 1, opacity: 0.7)
        stroke(.circle(center, 30), .line, 1)
        line(center.away(10, degrees: angle + 180), center.away(43, degrees: angle), .accent, 2.4)
        fill(.circle(center, 3.4), .ink)
        let next = clock.next.map { "\($0.prayer.title) \(clock.prayerText.shortTime($0.time))" } ?? ""
        sideText([(clock.time, 52, .ink), (next, 73, .secondary), (clock.hijri, 92, .accent)])
    }

    private func windows(of day: SkyDay) -> [(start: Date, end: Date)] {
        let ends: [(SakinaPrayer, SakinaPrayer)] = [
            (.fajr, .sunrise), (.dhuhr, .asr), (.asr, .maghrib), (.maghrib, .isha),
        ]
        let windows = ends.compactMap { start, end in
            day.times[start].flatMap { start in day.times[end].map { (start, $0) } }
        }
        return windows + [day.times[.isha].map { ($0, day.nextFajr) }].compactMap { $0 }
    }
}
