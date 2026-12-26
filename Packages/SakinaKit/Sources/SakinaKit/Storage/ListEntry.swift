import Foundation
import SwiftData

struct ListEntry<Item> {
    var item: Item
    var position: Int
    let addedOn: String
    var hiddenFrom: String?

    func isVisible(on day: WorshipDay) -> Bool {
        hiddenFrom.map { day.id < $0 } ?? true
    }

    mutating func hide(from day: WorshipDay) {
        hiddenFrom = min(hiddenFrom ?? day.id, day.id)
    }
}

protocol ListRecord: PersistentModel where ID == UUID {
    associatedtype Item: Identifiable where Item.ID == UUID
    var entry: ListEntry<Item> { get set }
    init(_ entry: ListEntry<Item>)
}

extension Array {
    func index<Item: Identifiable>(of id: Item.ID) -> Int? where Element == ListEntry<Item> {
        firstIndex { $0.item.id == id }
    }

    mutating func append<Item>(_ item: Item, on day: WorshipDay) where Element == ListEntry<Item> {
        append(ListEntry(item: item, position: (last?.position ?? -1) + 1, addedOn: day.id))
    }

    func order<Item: Identifiable>(
        moving id: Item.ID, by places: Int, on day: WorshipDay
    ) -> [Item.ID]? where Element == ListEntry<Item> {
        let shown = filter { $0.isVisible(on: day) }
        guard let index = shown.index(of: id), places != 0, shown.indices.contains(index + places) else { return nil }
        var order = shown.map(\.item.id)
        order.insert(order.remove(at: index), at: index + places)
        return order
    }

    mutating func arrange<Item: Identifiable>(in order: [Item.ID]) where Element == ListEntry<Item> {
        let positions = filter { order.contains($0.item.id) }.map(\.position)
        for (position, id) in zip(positions, order) {
            guard let entry = index(of: id) else { continue }
            self[entry].position = position
        }
        sort { $0.position < $1.position }
    }
}

extension ModelContext {
    func entries<Record: ListRecord>(of type: Record.Type) throws -> [ListEntry<Record.Item>] {
        try fetch(FetchDescriptor<Record>())
            .map(\.entry)
            .sorted { $0.position < $1.position }
    }

    func write<Record: ListRecord>(
        _ ids: Set<UUID>, of entries: [ListEntry<Record.Item>], as type: Record.Type
    ) throws {
        let unsaved = entries.filter { ids.contains($0.item.id) }
        guard !unsaved.isEmpty else { return }
        let records = try fetch(FetchDescriptor<Record>())
        for entry in unsaved {
            if let record = records.first(where: { $0.id == entry.item.id }) {
                record.entry = entry
            } else {
                insert(Record(entry))
            }
        }
    }
}

extension [String] {
    mutating func toggle(_ value: String) {
        if contains(value) {
            removeAll { $0 == value }
        } else {
            append(value)
        }
    }
}
