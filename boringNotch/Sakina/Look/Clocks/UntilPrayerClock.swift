import SakinaKit
import SwiftUI

extension ClockPen {
    func drawUntilPrayer(showsDate: Bool) {
        guard let day = clock.day, let next = clock.next, let title = clock.untilTitle, let minutes = clock.minutesLeft else {
            return
        }
        text(showsDate ? clock.hijri : title, x: readingX, y: 28, size: 13, reading, weight: .semibold, role: .accent)
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 || rest == 0 {
            text(clock.prayerText.length(minutes: minutes), x: readingX, y: 60, size: 27, reading, weight: .semibold)
        } else {
            text(clock.prayerText.length(minutes: hours * 60), x: readingX, y: 60, size: 27, reading, weight: .semibold)
            let left = String(
                localized: "clock.andMinutes", defaultValue: "\(clock.prayerText.length(minutes: rest))"
            )
            text(left, x: readingX, y: 86, size: 20, reading, weight: .light)
        }
        let previous = day.times.filter { $0.key != .sunrise && $0.value <= clock.now }.values.max() ?? clock.now
        let share = clock.now.timeIntervalSince(previous) / max(1, next.time.timeIntervalSince(previous))
        let width = Self.textWidth * min(max(share, 0), 1)
        let track = look.on(track: look.line)
        canvas.fill(bar(x: 14, width: Self.textWidth), with: .color(look.color(.line)))
        canvas.fill(
            bar(x: clock.isRTL ? 201 - width : 14, width: width), with: .color(Color(track.visible(look.accent)))
        )
    }

    private func bar(x: CGFloat, width: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: 100, width: width, height: 4), cornerRadius: 2)
    }
}
