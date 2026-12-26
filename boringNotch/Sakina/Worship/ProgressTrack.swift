import SakinaKit
import SwiftUI

struct ProgressTrack: View {
    let fraction: Double
    var tint: RGB?
    let height: CGFloat

    @Environment(\.look) private var look

    var body: some View {
        GeometryReader { proxy in
            Rectangle()
                .fill(Color(look.on(track: look.track).visible(tint ?? look.accent)))
                .frame(width: proxy.size.width * min(max(fraction, 0), 1))
        }
        .background(.look(.track))
        .clipShape(Capsule())
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
