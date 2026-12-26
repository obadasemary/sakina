import Foundation

extension NotchActivityID {
    public static let taskStart: NotchActivityID = "taskStart"
    public static let focusTimer: NotchActivityID = "focusTimer"
    public static let focusFinished: NotchActivityID = "focusFinished"
}

extension NotchRequest {
    public static func taskStart(until end: Date) -> NotchRequest {
        NotchRequest(
            id: .taskStart, priority: .timely, places: [.wings, .row, .header], lifetime: .seconds(30),
            whenBlocked: .wait(until: end), visibility: .always, blocksHoverOpen: true
        )
    }

    public static func focusTimer(_ session: FocusSession?) -> NotchRequest? {
        guard let session, !session.isOver, session.phase != .waiting else { return nil }
        return NotchRequest(
            id: .focusTimer, priority: .timer, places: [.wings], isActive: !session.isPaused,
            visibility: .unlessNotchHidden
        )
    }

    public static func focusFinished(at end: Date) -> NotchRequest {
        NotchRequest(
            id: .focusFinished, priority: .timely, places: [.wings, .row, .header], lifetime: .seconds(30),
            whenBlocked: .wait(until: end.addingTimeInterval(FocusSession.Event.longestDelay)),
            visibility: .always, blocksHoverOpen: true
        )
    }
}
