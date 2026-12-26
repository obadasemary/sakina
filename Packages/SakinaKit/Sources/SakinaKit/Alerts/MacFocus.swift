public enum MacFocus: Equatable, Sendable {
    case on, off, unknown, notAllowed

    public init(isAllowed: Bool, isFocused: Bool?) {
        self = switch (isAllowed, isFocused) {
        case (false, _): .notAllowed
        case (true, true?): .on
        case (true, false?): .off
        case (true, nil): .unknown
        }
    }
}

extension PrayerAlert {
    public func quieted(isOn: Bool, during focus: @autoclosure () -> MacFocus) -> PrayerAlert {
        guard case .adhan(let event) = self, isOn, focus() == .on else { return self }
        return .silent(event)
    }
}
