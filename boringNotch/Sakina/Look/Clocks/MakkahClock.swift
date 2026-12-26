import SwiftUI

extension ClockPen {
    func drawMakkah() {
        row(
            43, name: String(localized: "clock.makkahCity", defaultValue: "Makkah"), time: clock.makkahTime,
            period: clock.makkahPeriod, isMakkah: true
        )
        line(CGPoint(x: 14, y: 59), CGPoint(x: 201, y: 59), .line, 1)
        row(
            87, name: clock.city ?? String(localized: "clock.here", defaultValue: "Here"), time: clock.time,
            period: clock.period, isMakkah: false
        )
        text(clock.hijri, x: readingX, y: 108, size: 11, reading, role: .secondary)
    }

    private func row(_ y: CGFloat, name: String, time: String, period: String?, isMakkah: Bool) {
        let used = text(x: trailingX, y: y + 3, trailing, width: 115) { scale in
            let digits = Text(time)
                .font(style(30 * scale, isMakkah ? .semibold : .light))
                .foregroundStyle(look.color(.ink))
            guard let period else { return digits }
            return digits + Text(verbatim: " " + period)
                .font(style(12 * scale, .regular))
                .foregroundStyle(look.color(.secondary))
        }
        text(
            name, x: readingX, y: y, size: 13, reading, weight: .semibold, role: isMakkah ? .accent : .secondary,
            width: Self.textWidth - used - 8
        )
    }
}
