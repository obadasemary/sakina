extension NotchActivityID {
    public static let headphones: NotchActivityID = "headphones"
}

extension NotchRequest {
    public static func headphones() -> NotchRequest {
        NotchRequest(id: .headphones, priority: .system, places: [.wings], lifetime: .seconds(3), whenBlocked: .skip)
    }
}
