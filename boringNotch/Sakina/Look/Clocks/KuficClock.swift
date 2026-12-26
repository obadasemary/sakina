import SakinaKit
import SwiftUI

extension ClockPen {
    func drawKufic() {
        let cell: CGFloat = clock.time.count > 4 ? 6.6 : 7.6
        let top: CGFloat = 16
        let width = clock.time.reduce(-cell) { $0 + ($1 == ":" ? 2 : 6) * cell }
        var x = 107.5 - width / 2
        var role = LookStyle.Role.ink
        for character in clock.time {
            guard let rows = SquareKufic.rows(for: character) else {
                for row in [2, 4] {
                    let dot = CGRect(x: x, y: top + CGFloat(row) * cell, width: cell - 1, height: cell - 1)
                    fill(Path(dot), .secondary)
                }
                x += 2 * cell
                role = .accent
                continue
            }
            var digit = Path()
            for (row, cells) in rows.enumerated() {
                for (column, isFilled) in cells.enumerated() where isFilled {
                    digit.addRect(CGRect(
                        x: x + CGFloat(column) * cell, y: top + CGFloat(row) * cell, width: cell - 0.7, height: cell - 0.7
                    ))
                }
            }
            fill(digit, role)
            x += 6 * cell
        }
        let day = [clock.period, clock.weekday, clock.hijri].compactMap { $0 }.joined(separator: " · ")
        text(day, x: 107.5, y: 100, size: 12, .center, role: .secondary)
    }
}
