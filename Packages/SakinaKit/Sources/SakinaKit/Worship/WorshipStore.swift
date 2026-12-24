import CoreData
import Foundation
import SwiftData

public enum SunnahPrayer: String, CaseIterable, Codable, Sendable {
    case beforeFajr, beforeDhuhr, afterDhuhr, afterMaghrib, afterIsha, duha, witr

    public var rakaat: Int? {
        switch self {
        case .beforeFajr, .afterDhuhr, .afterMaghrib, .afterIsha: 2
        case .beforeDhuhr: 4
        case .duha, .witr: nil
        }
    }
}

public struct ExtraWorship: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
}

public struct CustomDhikr: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var text: String
    public var count: Int

    public init(id: UUID = UUID(), text: String, count: Int) {
        self.id = id
        self.text = text
        self.count = count
    }
}

public struct DaySummary: Equatable, Sendable {
    public var prayers: Set<SakinaPrayer> = []
    public var sunnah: Set<SunnahPrayer> = []
    public var extras: Set<UUID> = []
    public var quranPages = 0
    public var tasbeeh = Tasbeeh(target: .thirtyThree)
}

@MainActor @Observable
public final class WorshipStore {
    private typealias DayRecord = WorshipSchema.DayRecord
    private typealias ExtraWorshipRecord = WorshipSchema.ExtraWorshipRecord
    private typealias CustomDhikrRecord = WorshipSchema.CustomDhikrRecord

    private static let schema = Schema(versionedSchema: WorshipSchema.self)

    public private(set) var isSaving: Bool

    private let container: ModelContainer
    private let isOnDisk: Bool
    private var revision = 0
    @ObservationIgnored private var days: [String: DayMarks] = [:]
    @ObservationIgnored private var extraEntries: [ListEntry<ExtraWorship>]
    @ObservationIgnored private var dhikrEntries: [ListEntry<CustomDhikr>]
    @ObservationIgnored private var unsavedDays: Set<String> = []
    @ObservationIgnored private var unsavedEntries: Set<UUID> = []

    public init(url: URL) {
        do {
            let container = try Self.container(at: url)
            extraEntries = try Self.entries(of: ExtraWorshipRecord.self, in: container)
            dhikrEntries = try Self.entries(of: CustomDhikrRecord.self, in: container)
            self.container = container
            isOnDisk = true
        } catch {
            extraEntries = []
            dhikrEntries = []
            container = Self.temporaryContainer()
            isOnDisk = false
        }
        isSaving = isOnDisk
    }

    public func summary(of day: WorshipDay) -> DaySummary {
        let marks = shownMarks(of: day)
        return DaySummary(
            prayers: Set(marks.prayers.compactMap(SakinaPrayer.init)),
            sunnah: Set(marks.sunnah.compactMap(SunnahPrayer.init)),
            extras: Set(marks.extras.compactMap(UUID.init)),
            quranPages: marks.quranPages,
            tasbeeh: Self.decoded(marks.tasbeeh) ?? Tasbeeh(target: .thirtyThree)
        )
    }

    public func toggle(_ prayer: SakinaPrayer, on day: WorshipDay) {
        change(day) { $0.prayers.toggle(prayer.rawValue) }
    }

    public func toggle(_ sunnah: SunnahPrayer, on day: WorshipDay) {
        change(day) { $0.sunnah.toggle(sunnah.rawValue) }
    }

    public func toggle(extra id: UUID, on day: WorshipDay) {
        change(day) { $0.extras.toggle(id.uuidString) }
    }

    public func setQuranPages(_ pages: Int, on day: WorshipDay) {
        change(day) { $0.quranPages = max(pages, 0) }
    }

    public func setTasbeeh(_ tasbeeh: Tasbeeh, on day: WorshipDay) {
        change(day) { $0.tasbeeh = try JSONEncoder().encode(tasbeeh) }
    }

    public func counts(in set: AdhkarSetID, after prayer: SakinaPrayer?, on day: WorshipDay) -> [String: Int] {
        Self.allCounts(in: shownMarks(of: day))[Self.countsKey(set, after: prayer)] ?? [:]
    }

    public func setCounts(
        _ counts: [String: Int], in set: AdhkarSetID, after prayer: SakinaPrayer?, on day: WorshipDay
    ) {
        change(day) { marks in
            var all = Self.allCounts(in: marks)
            all[Self.countsKey(set, after: prayer)] = counts
            marks.adhkarCounts = try JSONEncoder().encode(all)
        }
    }

    public func extras(on day: WorshipDay) -> [ExtraWorship] {
        _ = revision
        return extraEntries.filter { $0.isVisible(on: day) }.map(\.item)
    }

    public func addExtra(name: String, on day: WorshipDay) {
        guard let name = name.trimmedOrNil else { return }
        let extra = ExtraWorship(id: UUID(), name: name)
        change(\.extraEntries, [extra.id]) { $0.append(extra, on: day) }
    }

    public func renameExtra(_ id: UUID, to name: String) {
        guard let name = name.trimmedOrNil, let index = extraEntries.index(of: id) else { return }
        change(\.extraEntries, [id]) { $0[index].item.name = name }
    }

    public func removeExtra(_ id: UUID, from day: WorshipDay) {
        guard let index = extraEntries.index(of: id) else { return }
        change(\.extraEntries, [id]) { $0[index].hide(from: day) }
    }

    public func customAdhkar(on day: WorshipDay) -> [CustomDhikr] {
        _ = revision
        return dhikrEntries.filter { $0.isVisible(on: day) }.map(\.item)
    }

    public func saveCustomDhikr(_ dhikr: CustomDhikr, on day: WorshipDay) {
        guard let text = dhikr.text.trimmedOrNil else { return }
        let dhikr = CustomDhikr(id: dhikr.id, text: text, count: dhikr.count)
        change(\.dhikrEntries, [dhikr.id]) { entries in
            if let index = entries.index(of: dhikr.id) {
                entries[index].item = dhikr
            } else {
                entries.append(dhikr, on: day)
            }
        }
    }

    public func removeCustomDhikr(_ id: UUID, from day: WorshipDay) {
        guard let index = dhikrEntries.index(of: id) else { return }
        change(\.dhikrEntries, [id]) { $0[index].hide(from: day) }
    }

    public func moveCustomAdhkar(fromOffsets: IndexSet, toOffset: Int) {
        let listed = dhikrEntries.filter { $0.hiddenFrom == nil }
        let moved = listed.indices.filter(fromOffsets.contains)
        let stayed = listed.indices.filter { !fromOffsets.contains($0) }
        let order = stayed.filter { $0 < toOffset } + moved + stayed.filter { $0 >= toOffset }
        change(\.dhikrEntries, listed.map(\.item.id)) { entries in
            for (position, index) in zip(listed.map(\.position), order) {
                guard let entry = entries.index(of: listed[index].item.id) else { continue }
                entries[entry].position = position
            }
            entries.sort { $0.position < $1.position }
        }
    }

    private func shownMarks(of day: WorshipDay) -> DayMarks {
        _ = revision
        return (try? marks(of: day)) ?? DayMarks()
    }

    private func marks(of day: WorshipDay) throws -> DayMarks {
        if let marks = days[day.id] { return marks }
        let marks = try Self.record(of: day.id, in: ModelContext(container))?.marks ?? DayMarks()
        days[day.id] = marks
        return marks
    }

    private func change(_ day: WorshipDay, _ edit: (inout DayMarks) throws -> Void) {
        save {
            var marks = try marks(of: day)
            try edit(&marks)
            days[day.id] = marks
            unsavedDays.insert(day.id)
        }
    }

    private func change<Item>(
        _ list: ReferenceWritableKeyPath<WorshipStore, [ListEntry<Item>]>, _ ids: [UUID],
        _ edit: (inout [ListEntry<Item>]) -> Void
    ) {
        save {
            edit(&self[keyPath: list])
            unsavedEntries.formUnion(ids)
        }
    }

    private func save(after edit: () throws -> Void) {
        do {
            try edit()
            let context = ModelContext(container)
            for id in unsavedDays {
                guard let marks = days[id] else { continue }
                let record = try Self.record(of: id, in: context) ?? Self.newRecord(of: id, in: context)
                record.marks = marks
            }
            try write(extraEntries, as: ExtraWorshipRecord.self, in: context)
            try write(dhikrEntries, as: CustomDhikrRecord.self, in: context)
            try context.save()
            unsavedDays = []
            unsavedEntries = []
            isSaving = isOnDisk
        } catch {
            isSaving = false
        }
        revision += 1
    }

    private func write<Record: ListRecord>(
        _ entries: [ListEntry<Record.Item>], as type: Record.Type, in context: ModelContext
    ) throws {
        let unsaved = entries.filter { unsavedEntries.contains($0.item.id) }
        guard !unsaved.isEmpty else { return }
        let records = try context.fetch(FetchDescriptor<Record>())
        for entry in unsaved {
            if let record = records.first(where: { $0.id == entry.item.id }) {
                record.entry = entry
            } else {
                context.insert(Record(entry))
            }
        }
    }

    private static func record(of day: String, in context: ModelContext) throws -> DayRecord? {
        try context.fetch(FetchDescriptor<DayRecord>(predicate: #Predicate { $0.day == day })).first
    }

    private static func newRecord(of day: String, in context: ModelContext) -> DayRecord {
        let record = DayRecord(day: day)
        context.insert(record)
        return record
    }

    private static func entries<Record: ListRecord>(
        of type: Record.Type, in container: ModelContainer
    ) throws -> [ListEntry<Record.Item>] {
        try ModelContext(container).fetch(FetchDescriptor<Record>())
            .map(\.entry)
            .sorted { $0.position < $1.position }
    }

    private static func container(at url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard !isFromNewerVersion(url) else { throw CocoaError(.persistentStoreIncompatibleVersionHash) }
        return try ModelContainer(
            for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
    }

    private static func isFromNewerVersion(_ url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let metadata = try? NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        let versions = metadata?[NSStoreModelVersionIdentifiersKey] as? [String] ?? []
        let current = "\(schema.version.major).\(schema.version.minor).\(schema.version.patch)"
        return versions.contains {
            $0.first?.isNumber == true && $0.compare(current, options: .numeric) == .orderedDescending
        }
    }

    private static func temporaryContainer() -> ModelContainer {
        do {
            return try ModelContainer(for: schema, configurations: ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            ))
        } catch {
            fatalError("The worship record cannot be kept in memory: \(error)")
        }
    }

    private static func countsKey(_ set: AdhkarSetID, after prayer: SakinaPrayer?) -> String {
        guard set == .afterPrayer, let prayer else { return set.rawValue }
        return "\(set.rawValue).\(prayer.rawValue)"
    }

    private static func allCounts(in marks: DayMarks) -> [String: [String: Int]] {
        decoded(marks.adhkarCounts) ?? [:]
    }

    private static func decoded<Value: Decodable>(_ data: Data?) -> Value? {
        data.flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }
}

private extension Array {
    func index<Item: Identifiable>(of id: Item.ID) -> Int? where Element == ListEntry<Item> {
        firstIndex { $0.item.id == id }
    }

    mutating func append<Item>(_ item: Item, on day: WorshipDay) where Element == ListEntry<Item> {
        append(ListEntry(item: item, position: (last?.position ?? -1) + 1, addedOn: day.id))
    }
}

private extension [String] {
    mutating func toggle(_ value: String) {
        if contains(value) {
            removeAll { $0 == value }
        } else {
            append(value)
        }
    }
}

private extension String {
    var trimmedOrNil: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
