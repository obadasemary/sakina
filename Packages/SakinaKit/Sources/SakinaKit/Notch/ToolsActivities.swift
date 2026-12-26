import Foundation

extension NotchActivityID {
    public static let linkCleaned: NotchActivityID = "linkCleaned"
    public static let keepAwake: NotchActivityID = "keepAwake"
    public static let keepAwakeEnded: NotchActivityID = "keepAwakeEnded"
    public static let airDropSent: NotchActivityID = "airDropSent"
}

extension NotchRequest {
    public static func linkCleaned() -> NotchRequest {
        NotchRequest(
            id: .linkCleaned, priority: .notice, places: [.wings], lifetime: .seconds(3), whenBlocked: .skip,
            visibility: .unlessNotchHidden
        )
    }

    public static func keepAwake() -> NotchRequest {
        NotchRequest(id: .keepAwake, priority: .status, places: [.wings], visibility: .unlessNotchHidden)
    }

    public static func keepAwakeEnded(at now: Date) -> NotchRequest {
        NotchRequest(
            id: .keepAwakeEnded, priority: .notice, places: [.wings], lifetime: .seconds(3),
            whenBlocked: .wait(until: now.addingTimeInterval(60)), visibility: .unlessNotchHidden
        )
    }

    public static func lowBattery(at now: Date) -> NotchRequest {
        var request = power()
        request.whenBlocked = .wait(until: now.addingTimeInterval(60))
        return request
    }

    public static func airDropSent() -> NotchRequest {
        NotchRequest(
            id: .airDropSent, priority: .system, places: [.wings], lifetime: .seconds(3), whenBlocked: .skip,
            visibility: .unlessNotchHidden
        )
    }
}
