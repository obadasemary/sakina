import Foundation

public struct ShortcutTile: Codable, Identifiable, Equatable, Sendable {
    public enum Action: Codable, Equatable, Sendable {
        case shortcut(identifier: String), app(bundleIdentifier: String), link(URL)
    }

    public let id: UUID
    public var name: String
    public let action: Action

    public init(id: UUID = UUID(), name: String, action: Action) {
        self.id = id
        self.name = name
        self.action = action
    }
}

public struct ShortcutTiles: Codable, Equatable, Sendable {
    private static let limit = 8

    public private(set) var tiles: [ShortcutTile]

    public init() {
        tiles = []
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let stored = try container.decode([StoredTile].self, forKey: .tiles)
        tiles = Array(stored.compactMap(\.tile).filter(Self.isAllowed).prefix(Self.limit))
    }

    public mutating func add(_ tile: ShortcutTile) -> Bool {
        guard tiles.count < Self.limit, Self.isAllowed(tile) else { return false }
        tiles.append(tile)
        return true
    }

    public mutating func rename(_ id: UUID, to name: String) {
        guard let index = index(of: id), let name = name.trimmedOrNil else { return }
        tiles[index].name = name
    }

    public mutating func move(_ id: UUID, by places: Int) {
        guard let index = index(of: id) else { return }
        let target = index + min(max(places, -index), tiles.count - 1 - index)
        tiles.insert(tiles.remove(at: index), at: target)
    }

    public mutating func remove(_ id: UUID) {
        tiles.removeAll { $0.id == id }
    }

    public static func link(from text: String) -> URL? {
        let text = visiblePart(of: text)
        guard !text.contains(where: \.isWhitespace) else { return nil }
        let scheme = URLComponents(string: text)?.scheme
        let isBare = scheme?.contains(".") ?? true
        guard let components = URLComponents(string: isBare ? "https://" + text : text),
              let url = components.url, isWebLink(url)
        else { return nil }
        if isBare, components.host?.split(separator: ".").count ?? 0 < 2 || components.user != nil { return nil }
        if isBare, scheme != nil, components.port == nil { return nil }
        return url
    }

    private static func visiblePart(of text: String) -> String {
        func isVisible(_ scalar: Unicode.Scalar) -> Bool {
            !scalar.properties.isWhitespace && scalar.properties.generalCategory != .format
        }
        let scalars = text.unicodeScalars
        guard let first = scalars.firstIndex(where: isVisible), let last = scalars.lastIndex(where: isVisible)
        else { return "" }
        return String(scalars[first...last])
    }

    private static func isWebLink(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: true),
              ["http", "https"].contains(components.scheme?.lowercased())
        else { return false }
        return components.host?.isEmpty == false
    }

    private static func isAllowed(_ tile: ShortcutTile) -> Bool {
        guard case .link(let url) = tile.action else { return true }
        return isWebLink(url)
    }

    private func index(of id: UUID) -> Int? {
        tiles.firstIndex { $0.id == id }
    }
}

private struct StoredTile: Decodable {
    let tile: ShortcutTile?

    init(from decoder: any Decoder) throws {
        tile = try? ShortcutTile(from: decoder)
    }
}

public struct SystemShortcut: Equatable, Sendable {
    public let name, identifier: String

    public init(name: String, identifier: String) {
        self.name = name
        self.identifier = identifier
    }

    public static func list(from output: String) -> [SystemShortcut] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            let line = line.trimmingCharacters(in: .whitespaces)
            guard line.hasSuffix(")"), let open = line.lastIndex(of: "(") else { return nil }
            let identifier = String(line[line.index(after: open)...].dropLast())
            guard UUID(uuidString: identifier) != nil, let name = String(line[..<open]).trimmedOrNil else { return nil }
            return SystemShortcut(name: name, identifier: identifier)
        }
    }
}
