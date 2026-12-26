import Defaults
import Foundation

enum ToolsPage: String, RailPage, Defaults.Serializable {
    case clipboard

    var title: String {
        switch self {
        case .clipboard: String(localized: "Clipboard")
        }
    }

    var icon: String {
        switch self {
        case .clipboard: "doc.on.clipboard"
        }
    }
}
