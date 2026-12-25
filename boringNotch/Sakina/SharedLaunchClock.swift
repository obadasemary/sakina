#if DEBUG
import AppKit
import SakinaKit

extension LaunchClock {
    @MainActor static let shared = LaunchClock(
        arguments: ProcessInfo.processInfo.arguments,
        launchedAt: NSRunningApplication.current.launchDate ?? .now,
        timeZone: PrayerConfiguration.current?.timeZone ?? .current
    )
}
#endif
