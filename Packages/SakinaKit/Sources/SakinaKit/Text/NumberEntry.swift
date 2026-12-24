import Foundation

public struct NumberEntry: Sendable {
    public private(set) var value: Int
    public var text: String

    private let range: ClosedRange<Int>
    private let format: PrayerTimeText

    public init(_ value: Int, in range: ClosedRange<Int>, format: PrayerTimeText) {
        self.range = range
        self.format = format
        self.value = range.nearest(to: value)
        text = format.number(self.value)
    }

    @discardableResult
    public mutating func commit() -> Bool {
        let old = value
        show(typedNumber ?? value)
        return value != old
    }

    public mutating func step(by amount: Int) {
        commit()
        show(value + amount)
    }

    public mutating func show(_ newValue: Int) {
        value = range.nearest(to: newValue)
        text = format.number(value)
    }

    private var typedNumber: Int? {
        var characters = text.unicodeScalars
            .filter { !$0.properties.isWhitespace && $0.properties.generalCategory != .format }
            .map(Character.init)[...]
        let isNegative = characters.first == "-"
        if isNegative { characters.removeFirst() }
        guard !characters.isEmpty else { return nil }
        var number = 0
        for character in characters {
            guard character.unicodeScalars.allSatisfy({ $0.properties.generalCategory == .decimalNumber }),
                  let digit = character.wholeNumberValue
            else { return nil }
            number = min(number * 10 + digit, range.upperBound)
        }
        return isNegative ? -number : number
    }
}

private extension ClosedRange<Int> {
    func nearest(to value: Int) -> Int {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
