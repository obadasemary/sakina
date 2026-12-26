import SwiftUI

struct CountRing: View {
    private static let size: CGFloat = 78
    private static let lineWidth: CGFloat = 6

    let fraction: Double
    let value: String
    let caption: String?

    @Environment(\.look) private var look

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(.look(.fill(.control)), lineWidth: Self.lineWidth)
            Circle()
                .inset(by: Self.lineWidth / 2)
                .trim(from: 0, to: min(max(fraction, 0), 1))
                .stroke(Color(look.on(track: look.fill(of: .control)).visible(look.accent)), lineWidth: Self.lineWidth)
                .rotationEffect(.degrees(-90))
                .environment(\.layoutDirection, .leftToRight)
            VStack(spacing: 0) {
                Text(value)
                    .font(.system(size: 22, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.look(.ink))
                    .minimumScaleFactor(0.6)
                if let caption {
                    Text(caption)
                        .font(.system(size: 10))
                        .foregroundStyle(.look(.secondary))
                }
            }
            .lineLimit(1)
            .padding(.horizontal, Self.lineWidth + 3)
        }
        .frame(width: Self.size, height: Self.size)
        .animation(.smooth(duration: 0.25), value: fraction)
    }
}
