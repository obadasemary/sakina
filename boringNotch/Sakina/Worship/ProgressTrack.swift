import SwiftUI

struct ProgressTrack: View {
    let fraction: Double
    let tint: Color
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(tint)
                .frame(width: proxy.size.width * min(max(fraction, 0), 1))
        }
        .background(Color.prayerSecondary.opacity(0.26))
        .clipShape(Capsule())
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
