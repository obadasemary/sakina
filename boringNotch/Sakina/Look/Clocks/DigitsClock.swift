import SwiftUI

extension ClockPen {
    func drawDigits() {
        text(x: readingX, y: 66, reading) { scale in
            let time = Text(clock.time)
                .font(style(58 * scale, .light))
                .tracking(-1)
                .foregroundStyle(look.color(.ink))
            guard let period = clock.period else { return time }
            return time + Text(verbatim: " " + period)
                .font(style(15 * scale, .medium))
                .foregroundStyle(look.color(.secondary))
        }
        let weekday = text(clock.weekday, x: trailingX, y: 94, size: 12, trailing, role: .secondary, width: 80)
        text(
            clock.hijri, x: readingX, y: 94, size: 14, reading, weight: .semibold, role: .accent,
            width: Self.textWidth - weekday - 8
        )
    }
}
