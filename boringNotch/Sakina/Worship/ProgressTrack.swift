import SwiftUI

struct ProgressTrack: View {
    let fraction: Double
    let tint: LookStyle.Role
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(.look(tint))
                .frame(width: proxy.size.width * min(max(fraction, 0), 1))
        }
        .background(.look(.secondary).opacity(0.26))
        .clipShape(Capsule())
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
