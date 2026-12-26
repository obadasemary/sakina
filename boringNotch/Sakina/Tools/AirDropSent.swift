import AppKit
import Defaults
import SakinaKit
import SwiftUI

extension NSSharingService {
    static var airDrop: NSSharingService? {
        NSSharingService(named: .sendViaAirDrop)
    }

    var isAirDrop: Bool {
        title == Self.airDrop?.title
    }
}

@MainActor
final class AirDropSent {
    static let shared = AirDropSent()

    private struct Held {
        let delegate: SharingLifecycleDelegate
        let service: NSSharingService
        let limit: Task<Void, Never>
    }

    private let limit: Duration
    private let isAirDrop: (NSSharingService) -> Bool
    private var held: [UUID: Held] = [:]

    init(limit: Duration = .seconds(3600), isAirDrop: @escaping (NSSharingService) -> Bool = \.isAirDrop) {
        self.limit = limit
        self.isAirDrop = isAirDrop
    }

    func hold(_ delegate: SharingLifecycleDelegate, for service: NSSharingService) {
        guard isAirDrop(service), !isHolding(delegate) else { return }
        held[delegate.id] = Held(delegate: delegate, service: service, limit: Task { [weak self, limit] in
            try? await Task.sleep(for: limit)
            guard !Task.isCancelled else { return }
            self?.end(delegate)
        })
    }

    func endAll() {
        held.values.map(\.delegate).forEach(end)
    }

    private func end(_ delegate: SharingLifecycleDelegate) {
        finished(delegate, succeeded: false)
        delegate.finishIfNeeded()
    }

    func isHolding(_ delegate: SharingLifecycleDelegate) -> Bool {
        held[delegate.id] != nil
    }

    func finished(_ delegate: SharingLifecycleDelegate, succeeded: Bool) {
        guard let ended = held.removeValue(forKey: delegate.id) else { return }
        ended.limit.cancel()
        if succeeded, Defaults[.alertAirDropSent] {
            NotchSlotController.shared.post(.airDropSent())
        }
    }
}

@MainActor
final class AirDropSentActivity: NotchActivityContent {
    let id = NotchActivityID.airDropSent

    func wings(in context: NotchContext) -> NotchWings? {
        TimelyAlertWings(icon: "paperplane.fill", text: String(localized: "Sent")) {
            EmptyView()
        }
        .sides(on: context.vm)
    }
}
