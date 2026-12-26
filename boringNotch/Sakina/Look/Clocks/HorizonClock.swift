import SakinaKit
import SwiftUI

extension ClockPen {
    func drawHorizon(showsDate: Bool) {
        guard let day = clock.day, let sunrise = day.times[.sunrise], let maghrib = day.times[.maghrib] else { return }
        let sun = ClockGeometry.sun(at: clock.now, in: day)
        let curve = Path { path in
            path.addLines((0...60).map { place(Double($0) / 60) })
        }
        fill(curve, .accent, opacity: 0.13)
        stroke(curve, .line, 1.5)
        line(CGPoint(x: 8, y: 70), CGPoint(x: 207, y: 70), .line, 1.5)
        let here = place(sun.progress)
        if sun.isDay {
            for prayer in [SakinaPrayer.dhuhr, .asr] {
                guard let time = day.times[prayer] else { continue }
                fill(.circle(place(ClockGeometry.sun(at: time, in: day).progress), 2.6), .secondary)
            }
        }
        fill(.circle(here, 11.5), .accent, opacity: 0.25)
        if sun.isDay {
            fill(.circle(here, 8), .accent)
        } else {
            moon(at: here, radius: 8, day: min(max(clock.hijriDay, 4), 26))
        }
        let isBeforeSunrise = clock.now < sunrise
        let start = sun.isDay ? sunrise : isBeforeSunrise ? day.previousMaghrib : maghrib
        let end = sun.isDay ? maghrib : isBeforeSunrise ? sunrise : day.nextSunrise
        text(clock.prayerText.shortTime(start), x: place(0).x, y: 89, size: 10.5, reading, role: .secondary)
        text(clock.prayerText.shortTime(end), x: place(1).x, y: 89, size: 10.5, trailing, role: .secondary)
        if showsDate {
            text(clock.hijri, x: 107, y: 103, size: 16, .center, weight: .semibold, role: .accent)
        } else {
            text(clock.timeWithPeriod, x: 107, y: 103, size: 24, .center, weight: .semibold)
        }
    }

    private func place(_ share: Double) -> CGPoint {
        CGPoint(x: clock.isRTL ? 195 - 175 * share : 20 + 175 * share, y: 70 - 50 * sin(.pi * share))
    }
}
