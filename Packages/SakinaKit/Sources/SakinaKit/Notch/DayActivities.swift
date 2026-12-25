import Foundation

extension NotchActivityID {
    public static let taskStart: NotchActivityID = "taskStart"
}

extension NotchRequest {
    public static func taskStart(until end: Date) -> NotchRequest {
        NotchRequest(
            id: .taskStart, priority: .timely, places: [.wings, .row, .header], lifetime: .seconds(30),
            whenBlocked: .wait(until: end), visibility: .always, blocksHoverOpen: true
        )
    }
}
