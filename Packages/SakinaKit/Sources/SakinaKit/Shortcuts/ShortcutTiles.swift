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
        tiles = Array(try container.decode([ShortcutTile].self, forKey: .tiles).prefix(Self.limit))
    }

    public mutating func add(_ tile: ShortcutTile) -> Bool {
        guard tiles.count < Self.limit else { return false }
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
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.contains(where: \.isWhitespace) else { return nil }
        let scheme = URLComponents(string: text)?.scheme
        let isBare = scheme?.contains(".") ?? true
        guard let components = URLComponents(string: isBare ? "https://" + text : text),
              ["http", "https"].contains(components.scheme?.lowercased()),
              let host = components.host, !host.isEmpty
        else { return nil }
        if isBare, host.split(separator: ".").count < 2 || components.user != nil { return nil }
        if isBare, scheme != nil, components.port == nil { return nil }
        return components.url
    }

    private func index(of id: UUID) -> Int? {
        tiles.firstIndex { $0.id == id }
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
