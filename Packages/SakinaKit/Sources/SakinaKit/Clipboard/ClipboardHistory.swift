import Foundation

public struct ClipboardItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let content: ClipboardContent
    public let originalLink: String?
    public let appName: String?
    public let copiedAt: Date

    public init(
        id: UUID = UUID(), content: ClipboardContent, originalLink: String? = nil, appName: String?, copiedAt: Date
    ) {
        self.id = id
        self.content = content
        self.originalLink = originalLink
        self.appName = appName
        self.copiedAt = copiedAt
    }

    var originalContent: ClipboardContent? {
        guard let originalLink, case .link(_, let title) = content else { return nil }
        return .link(originalLink, title: title)
    }
}

public enum ClipboardLifetime: String, CaseIterable, Sendable {
    case hour, day, untilQuit

    fileprivate var duration: TimeInterval? {
        switch self {
        case .hour: 3600
        case .day: 86400
        case .untilQuit: nil
        }
    }
}

public struct ClipboardHistory: Equatable, Sendable {
    private static let mostItems = 20
    private static let mostImageBytes = 50_000_000

    public private(set) var items: [ClipboardItem] = []

    public init() {}

    public mutating func add(_ item: ClipboardItem) {
        items.removeAll { $0.content.isSame(as: item.content) }
        items.insert(item, at: 0)
        items = Array(items.prefix(Self.mostItems))

        var imageBytes = items.reduce(0) { $0 + $1.content.imageBytes }
        while imageBytes > Self.mostImageBytes, let oldest = items.lastIndex(where: { $0.content.imageBytes > 0 }) {
            imageBytes -= items.remove(at: oldest).content.imageBytes
        }
    }

    public mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func removeAll() {
        items.removeAll()
    }

    public mutating func removeExpired(at now: Date, lifetime: ClipboardLifetime) {
        guard let duration = lifetime.duration else { return }
        items.removeAll { $0.copiedAt.addingTimeInterval(duration) <= now }
    }

    public func nextExpiry(lifetime: ClipboardLifetime) -> Date? {
        guard let duration = lifetime.duration else { return nil }
        return items.map(\.copiedAt).min()?.addingTimeInterval(duration)
    }

    func item(holding content: ClipboardContent) -> ClipboardItem? {
        items.first { $0.content.isSame(as: content) || $0.originalContent?.isSame(as: content) == true }
    }
}

extension ClipboardContent {
    fileprivate var imageBytes: Int {
        guard case .image(let data, _) = self else { return 0 }
        return data.count
    }

    fileprivate func isSame(as other: ClipboardContent) -> Bool {
        switch (self, other) {
        case (.text(let text), .text(let otherText)): text == otherText
        case (.link(let link, _), .link(let otherLink, _)): link == otherLink
        case (.image(let data, _), .image(let otherData, _)): data == otherData
        default: false
        }
    }
}
