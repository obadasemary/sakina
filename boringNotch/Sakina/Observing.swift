import Foundation
import Observation

extension NotificationCenter {
    @MainActor
    func observe<Owner: AnyObject & Sendable>(
        _ name: Notification.Name,
        for owner: Owner,
        perform action: @escaping @Sendable @MainActor (Owner) -> Void
    ) {
        addObserver(forName: name, object: nil, queue: .main) { [weak owner] _ in
            MainActor.assumeIsolated {
                guard let owner else { return }
                action(owner)
            }
        }
    }
}

extension PrayerLocationProvider {
    static func onChange<Owner: AnyObject & Sendable>(
        for owner: Owner,
        perform action: @escaping @Sendable @MainActor (Owner) -> Void
    ) {
        withObservationTracking {
            _ = shared.revision
        } onChange: { [weak owner] in
            Task { @MainActor in
                guard let owner else { return }
                onChange(for: owner, perform: action)
                action(owner)
            }
        }
    }
}
