import Defaults
import Foundation

enum ToolsPage: String, RailPage, Defaults.Serializable {
    case clipboard, system, shortcuts

    var title: String {
        switch self {
        case .clipboard: String(localized: "Clipboard")
        case .system: String(localized: "tools.system", defaultValue: "System")
        case .shortcuts: String(localized: "tools.shortcuts", defaultValue: "Shortcuts")
        }
    }

    var icon: String {
        switch self {
        case .clipboard: "doc.on.clipboard"
        case .system: "gauge.with.needle"
        case .shortcuts: "bolt"
        }
    }
}
