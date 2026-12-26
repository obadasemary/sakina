import SwiftUI

struct KhatamShape: Shape {
    func path(in rect: CGRect) -> Path {
        .khatam(at: CGPoint(x: rect.midX, y: rect.midY), radius: min(rect.width, rect.height) / 2)
    }
}

extension Path {
    static func khatam(at center: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        for turn in [0.0, 45] {
            path.addLines((0..<4).map { center.away(radius, degrees: turn + Double($0) * 90) })
            path.closeSubpath()
        }
        return path
    }
}
