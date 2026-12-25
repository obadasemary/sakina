public struct PlaybackHandover: Sendable {
    private let ownBundleID: String
    private var sourceWasQuiet = false

    public init(ownBundleID: String) {
        self.ownBundleID = ownBundleID
    }

    public mutating func tookSlot(sourceIsPlaying: Bool) {
        sourceWasQuiet = !sourceIsPlaying
    }

    public mutating func sourceReported(bundleID: String, isPlaying: Bool) -> Bool {
        guard isPlaying, bundleID != ownBundleID else {
            sourceWasQuiet = true
            return false
        }
        defer { sourceWasQuiet = false }
        return sourceWasQuiet
    }
}
