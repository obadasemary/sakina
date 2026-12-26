import SakinaKit
import SwiftUI

struct CompanionDrawing: View, Animatable {
    static let size = CGSize(width: 74, height: 80)

    private static let brass = Color(RGB(hex: 0xC79A45))
    private static let brightBrass = Color(RGB(hex: 0xE3BD6B))
    private static let night = Color(RGB(hex: 0x0B0D14))
    private static let flameHeart = Color(RGB(hex: 0xFFF6DC))
    private static let hangingStar = Color(RGB(hex: 0xFFF0C8))
    private static let dates = Color(RGB(hex: 0xA5562F))

    let shape: CompanionShape
    let light: RGB
    nonisolated var glow: Double
    nonisolated var strength: Double
    let breath: Double
    let flicker: Double

    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(glow, strength) }
        set {
            glow = newValue.first
            strength = newValue.second
        }
    }

    var body: some View {
        Canvas { canvas, size in
            var canvas = canvas
            canvas.scaleBy(x: size.width / Self.size.width, y: size.height / Self.size.height)
            canvas.opacity = strength
            switch shape {
            case .lantern: drawLantern(in: canvas)
            case .crescent: drawCrescent(in: canvas)
            case .star: drawStar(in: canvas)
            case .palm: drawPalm(in: canvas)
            }
        }
    }

    private var tint: Color { Color(light) }

    private func drawLantern(in canvas: GraphicsContext) {
        drawGlow(in: canvas, at: CGPoint(x: 37, y: 46), radius: 36)
        canvas.stroke(.circle(CGPoint(x: 37, y: 7), 4.5), with: .color(Self.brass), lineWidth: 2.6)
        let cap = Path { path in
            path.move(to: CGPoint(x: 27, y: 21))
            path.addQuadCurve(to: CGPoint(x: 37, y: 11), control: CGPoint(x: 28, y: 12))
            path.addQuadCurve(to: CGPoint(x: 47, y: 21), control: CGPoint(x: 46, y: 12))
            path.closeSubpath()
        }
        canvas.fill(cap, with: .color(Self.brass))
        canvas.fill(bar(x: 21, y: 21, width: 32, height: 4.5), with: .color(Self.brightBrass))
        let glass = Path { path in
            path.addLines(Self.points([(23, 25.5), (51, 25.5), (56, 45), (49, 65), (25, 65), (18, 45)]))
            path.closeSubpath()
        }
        canvas.fill(glass, with: .color(tint.opacity(0.17)))
        canvas.stroke(glass, with: .color(Self.brass), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        let ribs = Path { path in
            path.addLines(Self.points([(31, 25.5), (28, 45), (32, 65)]))
            path.addLines(Self.points([(43, 25.5), (46, 45), (42, 65)]))
        }
        canvas.stroke(ribs, with: .color(Self.brass.opacity(0.75)), lineWidth: 1.3)
        drawFlame(in: canvas, at: CGPoint(x: 37, y: 50), scale: 1)
        canvas.fill(bar(x: 22, y: 65, width: 30, height: 5), with: .color(Self.brightBrass))
        let foot = Path { path in
            path.addLines(Self.points([(26, 70), (48, 70), (51, 75), (23, 75)]))
            path.closeSubpath()
        }
        canvas.fill(foot, with: .color(Self.brass))
    }

    private func drawCrescent(in canvas: GraphicsContext) {
        drawGlow(in: canvas, at: CGPoint(x: 37, y: 42), radius: 37)
        let tips = (bottom: CGPoint(x: 52, y: 60), top: CGPoint(x: 47, y: 16))
        let crescent = Path { path in
            path.move(to: tips.bottom)
            path.addWideArc(from: tips.bottom, to: tips.top, radius: 27, isClockwise: true)
            path.addWideArc(from: tips.top, to: tips.bottom, radius: 22, isClockwise: false)
            path.closeSubpath()
        }
        canvas.fill(crescent, with: .color(tint))
        let thread = Path { path in
            path.move(to: tips.top)
            path.addLine(to: CGPoint(x: 47, y: 31))
        }
        canvas.stroke(thread, with: .color(Self.brass), lineWidth: 1.5)
        canvas.fill(.khatam(at: CGPoint(x: 47, y: 38), radius: 7.5), with: .color(Self.hangingStar))
    }

    private func drawStar(in canvas: GraphicsContext) {
        let center = CGPoint(x: 37, y: 42)
        drawGlow(in: canvas, at: center, radius: 37)
        canvas.fill(.khatam(at: center, radius: 29), with: .color(tint))
        canvas.fill(.khatam(at: center, radius: 18), with: .color(Self.night.opacity(0.82)))
        drawFlame(in: canvas, at: CGPoint(x: 37, y: 45), scale: 0.75)
    }

    private func drawPalm(in canvas: GraphicsContext) {
        drawGlow(in: canvas, at: CGPoint(x: 37, y: 36), radius: 36)
        let trunk = Path { path in
            path.move(to: CGPoint(x: 35, y: 34))
            path.addQuadCurve(to: CGPoint(x: 32, y: 75), control: CGPoint(x: 38, y: 54))
            path.addLine(to: CGPoint(x: 42, y: 75))
            path.addQuadCurve(to: CGPoint(x: 39, y: 34), control: CGPoint(x: 43, y: 54))
            path.closeSubpath()
        }
        canvas.fill(trunk, with: .color(Self.brass))
        let rings = Path { path in
            let marks: [(CGFloat, CGFloat, CGFloat)] = [(34, 45, 6), (34, 53, 7), (33, 61, 8), (33, 68, 9)]
            for (x, y, width) in marks {
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + width, y: y - 1))
            }
        }
        canvas.stroke(rings, with: .color(Self.night.opacity(0.5)), lineWidth: 1.2)
        let leaf = Path { path in
            path.move(to: .zero)
            path.addQuadCurve(to: CGPoint(x: 3, y: -31), control: CGPoint(x: -8, y: -16))
            path.addQuadCurve(to: .zero, control: CGPoint(x: 8, y: -14))
            path.closeSubpath()
        }
        let turns: [(Double, CGFloat)] = [(-78, 1), (-42, 1), (-8, 0.9), (28, 1), (66, 1), (100, 0.8), (-112, 0.8)]
        for (turn, scale) in turns {
            var leaves = canvas
            leaves.translateBy(x: 37, y: 33)
            leaves.rotate(by: .degrees(turn))
            leaves.scaleBy(x: scale, y: scale)
            leaves.fill(leaf, with: .color(tint))
        }
        for x in [33.0, 41] {
            canvas.fill(.circle(CGPoint(x: x, y: 38), 3), with: .color(Self.dates))
        }
    }

    private static func points(_ pairs: [(CGFloat, CGFloat)]) -> [CGPoint] {
        pairs.map { CGPoint(x: $0.0, y: $0.1) }
    }

    private func drawGlow(in canvas: GraphicsContext, at center: CGPoint, radius: CGFloat) {
        canvas.fill(.circle(center, radius), with: .radialGradient(
            Gradient(colors: [tint.opacity(glow * breath), tint.opacity(0)]),
            center: center, startRadius: 0, endRadius: radius
        ))
    }

    private func drawFlame(in canvas: GraphicsContext, at center: CGPoint, scale: CGFloat) {
        var canvas = canvas
        canvas.translateBy(x: center.x, y: center.y + 10 * scale)
        canvas.scaleBy(x: scale * (1 - 0.06 * flicker), y: scale * (1 + 0.07 * flicker))
        canvas.translateBy(x: 0, y: -10)
        let flame = Path { path in
            path.move(to: CGPoint(x: 0, y: -15))
            path.addCurve(to: CGPoint(x: 8, y: 2), control1: CGPoint(x: 6, y: -7), control2: CGPoint(x: 8, y: -3))
            path.addArc(
                center: CGPoint(x: 0, y: 2), radius: 8, startAngle: .zero, endAngle: .degrees(180), clockwise: false
            )
            path.addCurve(to: CGPoint(x: 0, y: -15), control1: CGPoint(x: -8, y: -3), control2: CGPoint(x: -5, y: -5))
            path.closeSubpath()
        }
        let heart = Path { path in
            path.move(to: CGPoint(x: 0, y: -5))
            path.addCurve(to: CGPoint(x: 4, y: 4), control1: CGPoint(x: 3, y: -1), control2: CGPoint(x: 4, y: 1))
            path.addArc(
                center: CGPoint(x: 0, y: 4), radius: 4, startAngle: .zero, endAngle: .degrees(180), clockwise: false
            )
            path.addCurve(to: CGPoint(x: 0, y: -5), control1: CGPoint(x: -4, y: 1), control2: CGPoint(x: -2, y: 0))
            path.closeSubpath()
        }
        canvas.fill(flame, with: .color(tint))
        canvas.fill(heart, with: .color(Self.flameHeart))
    }

    private func bar(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerRadius: 2)
    }
}

private extension Path {
    mutating func addWideArc(from start: CGPoint, to end: CGPoint, radius: CGFloat, isClockwise: Bool) {
        let half = CGPoint(x: (end.x - start.x) / 2, y: (end.y - start.y) / 2)
        let halfLength = hypot(half.x, half.y)
        let distance = sqrt(max(0, radius * radius - halfLength * halfLength)) * (isClockwise ? 1 : -1)
        let center = CGPoint(
            x: start.x + half.x + half.y / halfLength * distance, y: start.y + half.y - half.x / halfLength * distance
        )
        addArc(
            center: center, radius: radius,
            startAngle: .radians(atan2(start.y - center.y, start.x - center.x)),
            endAngle: .radians(atan2(end.y - center.y, end.x - center.x)),
            clockwise: !isClockwise
        )
    }
}
