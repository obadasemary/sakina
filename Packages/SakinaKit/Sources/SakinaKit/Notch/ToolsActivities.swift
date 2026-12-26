import Foundation

extension NotchActivityID {
    public static let linkCleaned: NotchActivityID = "linkCleaned"
}

extension NotchRequest {
    public static func linkCleaned() -> NotchRequest {
        NotchRequest(
            id: .linkCleaned, priority: .notice, places: [.wings], lifetime: .seconds(3), whenBlocked: .skip,
            visibility: .unlessNotchHidden
        )
    }
}
