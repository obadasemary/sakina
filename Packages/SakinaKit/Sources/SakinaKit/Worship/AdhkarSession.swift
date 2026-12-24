public struct AdhkarSession: Equatable, Sendable {
    private let steps: [DhikrStep]
    public private(set) var index: Int
    public private(set) var counts: [String: Int]

    public init(steps: [DhikrStep], counts: [String: Int]) {
        var kept: [String: Int] = [:]
        for step in steps {
            guard let count = counts[step.id] else { continue }
            kept[step.id] = min(max(count, 0), step.count)
        }
        self.steps = steps
        self.counts = kept
        index = steps.firstIndex { kept[$0.id, default: 0] < $0.count } ?? max(steps.count - 1, 0)
    }

    public var current: DhikrStep? {
        steps.indices.contains(index) ? steps[index] : nil
    }

    public var isCurrentFull: Bool {
        current.map(isFull) ?? false
    }

    public var isComplete: Bool {
        !steps.isEmpty && steps.allSatisfy(isFull)
    }

    public mutating func tap() -> Bool {
        guard let current, !isFull(current) else { return false }
        counts[current.id, default: 0] += 1
        return isFull(current)
    }

    public mutating func forward() {
        if index < steps.count - 1 { index += 1 }
    }

    public mutating func back() {
        if index > 0 { index -= 1 }
    }

    private func isFull(_ step: DhikrStep) -> Bool {
        counts[step.id, default: 0] >= step.count
    }
}
