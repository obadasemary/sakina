import SwiftUI

struct LookChoice<Preview: View>: View {
    let title: String
    let isChosen: Bool
    let choose: () -> Void
    @ViewBuilder let preview: Preview

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        Button(action: choose) {
            VStack(spacing: 6) {
                preview
                    .clipShape(shape)
                    .overlay {
                        shape.strokeBorder(
                            isChosen ? Color.effectiveAccent : .primary.opacity(0.15), lineWidth: isChosen ? 3 : 1
                        )
                    }
                Text(title)
                    .font(.callout)
                    .fontWeight(isChosen ? .semibold : .regular)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
