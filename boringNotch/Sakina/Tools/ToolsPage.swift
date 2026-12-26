import Defaults
import Foundation

enum ToolsPage: String, RailPage, Defaults.Serializable {
    case clipboard, system

    var title: String {
        switch self {
        case .clipboard: String(localized: "Clipboard")
        case .system: String(localized: "tools.system", defaultValue: "System")
        }
    }

    var icon: String {
        switch self {
        case .clipboard: "doc.on.clipboard"
        case .system: "gauge.with.needle"
        }
    }
}
