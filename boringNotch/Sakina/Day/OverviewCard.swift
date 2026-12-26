import SwiftUI

enum CardMetrics {
    static let padding: CGFloat = 11
    static let cornerRadius: CGFloat = 11
    static let spacing: CGFloat = 6
}

struct OverviewCard<Content: View>: View {
    let label: String
    let value: String
    var isCurrent = false
    let action: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .font(.system(size: 12))
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, CardMetrics.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: CardMetrics.cornerRadius)
                    .fill(isCurrent ? Color.prayerCurrent : .prayerCard)
                    .strokeBorder(isCurrent ? Color.prayerGreen.opacity(0.5) : .clear)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

struct CardCaption: View {
    let text: String
    var tint = Color.prayerSecondary

    var body: some View {
        Text(text)
            .font(.system(size: 10.5))
            .monospacedDigit()
            .foregroundStyle(tint)
            .lineLimit(1)
    }
}

struct QuietLine: View {
    let text: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            QuietText(text: text)
                .padding(.horizontal, CardMetrics.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct QuietText: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Color.prayerSecondary)
            .lineLimit(2)
    }
}

struct CardRow: Layout {
    let shares: [CGFloat]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let free = bounds.width - CardMetrics.spacing * CGFloat(shares.count - 1)
        var x = bounds.minX
        for (share, card) in zip(shares, subviews) {
            let width = free * share / shares.reduce(0, +)
            card.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + CardMetrics.spacing
        }
    }
}
