import Defaults
import SwiftUI

struct ToolsTabView: View {
    @Default(.toolsPage) private var page
    let onScrollAreaHover: (Bool) -> Void

    var body: some View {
        switch page {
        case .clipboard: ClipboardPageView(onScrollAreaHover: onScrollAreaHover)
        }
    }
}
