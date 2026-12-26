import SakinaKit
import Testing

struct FrontAppsTests {
    @Test
    func anAppLeftWithinTheSameSecondStillCounts() {
        var apps = FrontApps(current: "com.apple.finder")
        _ = apps.takeSinceLastCheck()
        apps.activated("com.apple.Passwords")
        apps.activated("com.apple.Safari")
        #expect(apps.takeSinceLastCheck() == ["com.apple.finder", "com.apple.Passwords", "com.apple.Safari"])
        #expect(apps.takeSinceLastCheck() == ["com.apple.Safari"])
    }

    @Test
    func theAppInFrontCountsInEveryCheck() {
        var apps = FrontApps(current: "com.apple.Passwords")
        for _ in 1...3 {
            #expect(apps.takeSinceLastCheck() == ["com.apple.Passwords"])
        }
    }

    @Test(arguments: [nil, "", " "])
    func anUnknownAppMakesTheWholeCheckUnknown(unknown: String?) {
        var apps = FrontApps(current: unknown)
        #expect(apps.takeSinceLastCheck().isEmpty)
        #expect(apps.takeSinceLastCheck().isEmpty)

        apps.activated("com.apple.Safari")
        #expect(apps.takeSinceLastCheck().isEmpty)
        #expect(apps.takeSinceLastCheck() == ["com.apple.Safari"])

        apps.activated(unknown)
        apps.activated("com.apple.Safari")
        #expect(apps.takeSinceLastCheck().isEmpty)
        #expect(apps.takeSinceLastCheck() == ["com.apple.Safari"])
    }
}
