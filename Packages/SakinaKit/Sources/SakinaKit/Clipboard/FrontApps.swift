import Foundation

public struct FrontApps: Equatable, Sendable {
    private var current: String?
    private var seen: Set<String> = []
    private var sawUnknownApp = false

    public init(current: String?) {
        activated(current)
    }

    public mutating func activated(_ bundleIdentifier: String?) {
        let identifier = bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        current = identifier.isEmpty ? nil : identifier
        countCurrent()
    }

    public mutating func takeSinceLastCheck() -> Set<String> {
        let apps = sawUnknownApp ? [] : seen
        seen = []
        sawUnknownApp = false
        countCurrent()
        return apps
    }

    private mutating func countCurrent() {
        if let current {
            seen.insert(current)
        } else {
            sawUnknownApp = true
        }
    }
}
