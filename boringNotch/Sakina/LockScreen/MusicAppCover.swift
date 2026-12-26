import AppKit

extension MusicManager {
    var isMusicApp: Bool {
        bundleIdentifier.map(MusicApps.contains) ?? false
    }

    var musicAppCover: NSImage? {
        isMusicApp && artworkBundleIdentifier == bundleIdentifier ? albumArt : nil
    }
}

@MainActor
private enum MusicApps {
    private static var known: [String: Bool] = [:]

    static func contains(_ bundleIdentifier: String) -> Bool {
        if let isMusicApp = known[bundleIdentifier] { return isMusicApp }
        let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier).flatMap(Bundle.init)
        let category = app?.object(forInfoDictionaryKey: "LSApplicationCategoryType") as? String
        let isMusicApp = category == "public.app-category.music"
        known[bundleIdentifier] = isMusicApp
        return isMusicApp
    }
}
