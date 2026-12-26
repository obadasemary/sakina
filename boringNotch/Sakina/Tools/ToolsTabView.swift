import Defaults
import SwiftUI

struct ToolsTabView: View {
    @Default(.toolsPage) private var page
    @Environment(ToolsNotchState.self) private var toolsState
    let onScrollAreaHover: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            PageRail(selection: chosenPage)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: page) {
            if page != .clipboard {
                toolsState.coverClipboard()
            }
        }
    }

    private var chosenPage: Binding<ToolsPage> {
        Binding {
            page
        } set: {
            page = $0
            toolsState.showClipboard()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .clipboard: ClipboardPageView(onScrollAreaHover: onScrollAreaHover)
        case .system: SystemPageView()
        case .shortcuts: ShortcutsPageView()
        }
    }
}
