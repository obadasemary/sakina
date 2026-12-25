import SwiftUI

protocol RailPage: CaseIterable, Hashable where AllCases: RandomAccessCollection {
    var title: String { get }
    var icon: String { get }
}

struct PageRail<Page: RailPage>: View {
    @Binding var selection: Page

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Page.allCases, id: \.self) { page in
                Button {
                    selection = page
                } label: {
                    Image(systemName: page.icon)
                        .font(.system(size: 14))
                        .foregroundStyle(page == selection ? Color.prayerGold : Color.prayerSecondary)
                        .frame(width: 32, height: 26)
                        .background(
                            page == selection ? Color.prayerControl : .clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(page.title)
                .accessibilityLabel(page.title)
                .accessibilityAddTraits(page == selection ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .background(InactiveAppTooltips())
    }
}

private struct InactiveAppTooltips: NSViewRepresentable {
    final class WindowConfigurator: NSView {
        override func viewWillMove(toWindow newWindow: NSWindow?) {
            super.viewWillMove(toWindow: newWindow)
            newWindow?.allowsToolTipsWhenApplicationIsInactive = true
        }
    }

    func makeNSView(context: Context) -> WindowConfigurator {
        WindowConfigurator()
    }

    func updateNSView(_ nsView: WindowConfigurator, context: Context) {}
}
