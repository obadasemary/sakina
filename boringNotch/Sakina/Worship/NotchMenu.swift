import SwiftUI

struct NotchMenu<Option: Hashable>: View {
    let options: [Option]
    let selection: Option
    let title: (Option) -> String
    var alignment = Alignment.topLeading
    var insets = EdgeInsets()
    var onScrollAreaHover: (Bool) -> Void = { _ in }
    let choose: (Option) -> Void
    let close: () -> Void

    @Environment(\.look) private var look
    @State private var hoveredOption: Option?
    @State private var isScrollable = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture(perform: close)
            .accessibilityHidden(true)
            .overlay(alignment: alignment) {
                ViewThatFits(in: .vertical) {
                    list
                    ScrollViewReader { proxy in
                        ScrollArea(fadesBottom: false, onOverflowChange: { isScrollable = $0 }) {
                            list
                        }
                        .onAppear { proxy.scrollTo(selection, anchor: .center) }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                .lookSurface(.control, in: RoundedRectangle(cornerRadius: 10))
                .background { IslandFill(palette: look, isSolid: true) }
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape, close)
                .padding(insets)
            }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                Button {
                    choose(option)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.look(.accent))
                            .opacity(option == selection ? 1 : 0)
                        Text(title(option))
                            .font(.system(size: 12))
                            .foregroundStyle(.look(.ink))
                    }
                    .padding(.leading, 8)
                    .padding(.trailing, 14)
                    .frame(height: 23)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.look(.secondary).opacity(option == hoveredOption ? 0.26 : 0))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hoveredOption = $0 ? option : nil }
                .accessibilityLabel(title(option))
                .accessibilityAddTraits(option == selection ? .isSelected : [])
            }
        }
        .padding(4)
        .fixedSize()
    }
}
