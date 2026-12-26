import SakinaKit
import SwiftUI

struct ClockPen {
    enum Side {
        case left, center, right
    }

    static let size = CGSize(width: 215, height: 118)
    static let textWidth: CGFloat = 187
    static let dialCenterY: CGFloat = 59
    private static let sideTextWidth: CGFloat = 88
    private static let smallestScale: CGFloat = 0.7

    var canvas: GraphicsContext
    let look: LookPalette
    let font: ClockFont
    let clock: ClockContext

    var reading: Side { clock.isRTL ? .right : .left }
    var trailing: Side { clock.isRTL ? .left : .right }
    var readingX: CGFloat { clock.isRTL ? 201 : 14 }
    var trailingX: CGFloat { clock.isRTL ? 14 : 201 }
    var dialX: CGFloat { clock.isRTL ? 157 : 58 }
    var sideX: CGFloat { clock.isRTL ? 98 : 117 }

    func style(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        switch font {
        case .plain: .system(size: size, weight: weight).monospacedDigit()
        case .rounded: .system(size: size, weight: weight, design: .rounded).monospacedDigit()
        case .plex: .dhikr(size: size)
        }
    }

    @discardableResult
    func text(
        _ string: String, x: CGFloat, y: CGFloat, size: CGFloat, _ side: Side, weight: Font.Weight = .regular,
        role: LookStyle.Role = .ink, width: CGFloat = textWidth
    ) -> CGFloat {
        text(x: x, y: y, side, width: width) { scale in
            Text(string)
                .font(style(size * scale, weight))
                .foregroundStyle(look.color(role))
        }
    }

    @discardableResult
    func text(x: CGFloat, y: CGFloat, _ side: Side, width: CGFloat = textWidth, _ content: (CGFloat) -> Text) -> CGFloat {
        func resolved(_ scale: CGFloat) -> GraphicsContext.ResolvedText {
            let mark = clock.isRTL ? "\u{2067}" : "\u{2066}"
            return canvas.resolve(Text(verbatim: mark) + content(scale) + Text(verbatim: "\u{2069}"))
        }
        let unlimited = CGSize(width: CGFloat.infinity, height: .infinity)
        var text = resolved(1)
        var size = text.measure(in: unlimited)
        if size.width > width {
            text = resolved(max(Self.smallestScale, width / size.width * 0.99))
            size = text.measure(in: unlimited)
        }
        let shown = min(size.width.rounded(.up), width)
        let left = switch side {
        case .left: x
        case .center: x - shown / 2
        case .right: x - shown
        }
        canvas.draw(text, in: CGRect(
            x: left, y: y - text.firstBaseline(in: size), width: shown, height: size.height
        ))
        return shown
    }

    func sideText(_ rows: [(text: String, y: CGFloat, role: LookStyle.Role)], size: CGFloat = 26) {
        for (index, row) in rows.enumerated() {
            text(
                row.text, x: sideX, y: row.y, size: index == 0 ? size : 12, reading,
                weight: index == 0 ? .semibold : .regular, role: row.role, width: Self.sideTextWidth
            )
        }
    }

    func fill(_ path: Path, _ role: LookStyle.Role, opacity: Double = 1) {
        canvas.fill(path, with: .color(look.color(role).opacity(opacity)))
    }

    func stroke(_ path: Path, _ role: LookStyle.Role, _ width: CGFloat, opacity: Double = 1) {
        canvas.stroke(
            path, with: .color(look.color(role).opacity(opacity)),
            style: StrokeStyle(lineWidth: width, lineJoin: .round)
        )
    }

    func line(_ start: CGPoint, _ end: CGPoint, _ role: LookStyle.Role, _ width: CGFloat) {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        canvas.stroke(path, with: .color(look.color(role)), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    func erase(_ path: Path) {
        var eraser = canvas
        eraser.blendMode = .destinationOut
        eraser.fill(path, with: .color(.black))
    }

    func moon(at center: CGPoint, radius: CGFloat, day: Int, opacity: Double = 1) {
        fill(.circle(center, radius), .ink, opacity: 0.12 * opacity)
        fill(.moon(at: center, radius: radius, phase: ClockGeometry.moonPhase(hijriDay: day)), .accent, opacity: opacity)
    }
}

extension CGPoint {
    func away(_ distance: CGFloat, degrees: Double) -> CGPoint {
        let angle = CGFloat(degrees) * .pi / 180
        return CGPoint(x: x + distance * sin(angle), y: y - distance * cos(angle))
    }
}

extension Path {
    static func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }

    static func arc(_ center: CGPoint, _ radius: CGFloat, from start: Double, to end: Double) -> Path {
        var path = Path()
        path.addArc(
            center: center, radius: radius, startAngle: .degrees(start - 90), endAngle: .degrees(end - 90),
            clockwise: false
        )
        return path
    }

    static func moon(at center: CGPoint, radius: CGFloat, phase: Double) -> Path {
        let limb: CGFloat = phase < 0.5 ? radius : -radius
        let shadow = limb * cos(2 * .pi * phase)
        let angles = stride(from: -90.0, through: 90, by: 5).map { $0 * .pi / 180 }
        func edge(_ width: CGFloat) -> [CGPoint] {
            angles.map { CGPoint(x: center.x + width * cos($0), y: center.y + radius * sin($0)) }
        }
        var path = Path()
        path.addLines(edge(limb) + edge(shadow).reversed())
        path.closeSubpath()
        return path
    }
}
