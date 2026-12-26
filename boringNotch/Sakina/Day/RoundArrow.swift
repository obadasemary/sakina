import SwiftUI

struct RoundArrow: View {
    static let dateWidth: CGFloat = 162
    private static let hitMargin: CGFloat = 5

    let symbol: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color.prayerSecondary)
                .frame(width: 18, height: 18)
                .background(Color.prayerControl, in: Circle())
                .padding(Self.hitMargin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(-Self.hitMargin)
        .accessibilityLabel(label)
    }
}
