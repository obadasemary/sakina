import Defaults
import Foundation

enum CompanionShape: String, CaseIterable, Defaults.Serializable {
    case lantern, crescent, star, palm
}

enum CompanionMotion: String, CaseIterable, Defaults.Serializable {
    case sway, breathe, still
}
