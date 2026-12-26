public struct LockScreenGate: Codable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case state, macOSVersion, isTouchingSkyLight
    }

    private enum State: String, Codable {
        case off, on, offAfterCrash, offAfterUpdate
    }

    public enum Status: Equatable, Sendable {
        case off, on, unavailable, offAfterCrash, offAfterUpdate
    }

    private var state: State
    private var macOSVersion: Int
    private var isTouchingSkyLight = false

    public init(isOn: Bool, macOSVersion: Int) {
        state = isOn ? .on : .off
        self.macOSVersion = macOSVersion
    }

    public func status(isAvailable: Bool) -> Status {
        guard isAvailable else { return .unavailable }
        return switch state {
        case .off: .off
        case .on: .on
        case .offAfterCrash: .offAfterCrash
        case .offAfterUpdate: .offAfterUpdate
        }
    }

    public mutating func turn(on isOn: Bool, macOSVersion: Int) {
        state = isOn ? .on : .off
        self.macOSVersion = macOSVersion
    }

    public mutating func launched(macOSVersion: Int) {
        if isTouchingSkyLight {
            isTouchingSkyLight = false
            state = .offAfterCrash
        } else if state == .on, macOSVersion != self.macOSVersion {
            state = .offAfterUpdate
        }
        self.macOSVersion = macOSVersion
    }

    public mutating func willTouchSkyLight() {
        isTouchingSkyLight = true
    }

    public mutating func settled() {
        isTouchingSkyLight = false
    }
}
