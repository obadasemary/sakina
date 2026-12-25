public struct AlertSoundRule<ID: Equatable & Sendable>: Sendable {
    private var shown: [ID] = []

    public init() {}

    public mutating func shouldPlay(for id: ID, isOn: Bool, isAdhanSounding: Bool) -> Bool {
        guard !shown.contains(id) else { return false }
        shown.append(id)
        return isOn && !isAdhanSounding
    }
}
