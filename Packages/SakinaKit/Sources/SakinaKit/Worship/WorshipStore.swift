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

    var isEmpty: Bool {
        prayers.isEmpty && sunnah.isEmpty && extras.isEmpty && quranPages == 0 && tasbeeh.total == 0
    }
}

@MainActor @Observable
public final class WorshipStore {
    private typealias DayRecord = WorshipSchema.DayRecord
    private typealias ExtraWorshipRecord = WorshipSchema.ExtraWorshipRecord
    private typealias CustomDhikrRecord = WorshipSchema.CustomDhikrRecord

    public var isSaving: Bool { file.isSaving }
    public var revision: Int { file.revision }

    private let file: StoreFile
    @ObservationIgnored private var days: [String: DayMarks] = [:]
    @ObservationIgnored private var unreadDays: Set<String> = []
    @ObservationIgnored private var extraEntries: [ListEntry<ExtraWorship>]
    @ObservationIgnored private var dhikrEntries: [ListEntry<CustomDhikr>]
    @ObservationIgnored private var unsavedDays: Set<String> = []
    @ObservationIgnored private var unsavedEntries: Set<UUID> = []

    public init(url: URL) {
        var extras: [ListEntry<ExtraWorship>] = []
        var adhkar: [ListEntry<CustomDhikr>] = []
        file = StoreFile(WorshipSchema.self, url: url) { context in
            let savedExtras = try context.entries(of: ExtraWorshipRecord.self)
            adhkar = try context.entries(of: CustomDhikrRecord.self)
            extras = savedExtras
        }
        extraEntries = extras
        dhikrEntries = adhkar
    }

    public func isSaving(on day: WorshipDay) -> Bool {
        _ = file.revision
        return canRead(day) && isSaving
    }

    public func hasRead(_ day: WorshipDay) -> Bool {
        _ = file.revision
        return file.isOnDisk && !unreadDays.contains(day.id) && canRead(day)
    }

    func canRead(_ day: WorshipDay) -> Bool {
        (try? marks(of: day)) != nil
    }

    public func summary(of day: WorshipDay) -> DaySummary {
        Self.summary(of: shownMarks(of: day))
    }

    public var firstDay: WorshipDay? {
        _ = file.revision
        let unsaved = unsavedDays.filter { days[$0].map(isAnythingShown) ?? false }.min()
        let saved = try? ModelContext(file.container)
            .first(by: SortDescriptor(\DayRecord.day, comparator: .lexical)) {
                !unsavedDays.contains($0.day) && isAnythingShown(in: $0.marks)
            }
        return [unsaved, saved?.day].compactMap(\.self).min().map(WorshipDay.init)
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
        change(day) { marks in
            let _: Tasbeeh? = try Self.decoded(marks.tasbeeh)
            marks.tasbeeh = try JSONEncoder().encode(tasbeeh)
        }
    }

    public func counts(in set: AdhkarSetID, after prayer: SakinaPrayer?, on day: WorshipDay) -> [String: Int] {
        (try? Self.allCounts(in: shownMarks(of: day)))?[Self.countsKey(set, after: prayer)] ?? [:]
    }

    public func setCounts(
        _ counts: [String: Int], in set: AdhkarSetID, after prayer: SakinaPrayer?, on day: WorshipDay
    ) {
        change(day) { marks in
            var all = try Self.allCounts(in: marks)
            all[Self.countsKey(set, after: prayer)] = counts
            marks.adhkarCounts = try JSONEncoder().encode(all)
        }
    }

    public func extras(on day: WorshipDay) -> [ExtraWorship] {
        _ = file.revision
        return extraEntries.filter { $0.isVisible(on: day) }.map(\.item)
    }

    func extras(marked: Set<UUID>) -> [ExtraWorship] {
        _ = file.revision
        return extraEntries.map(\.item).filter { marked.contains($0.id) }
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
        _ = file.revision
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

    public func moveCustomDhikr(_ id: UUID, by places: Int, on day: WorshipDay) {
        guard let order = dhikrEntries.order(moving: id, by: places, on: day) else { return }
        change(\.dhikrEntries, order) { $0.arrange(in: order) }
    }

    private func shownMarks(of day: WorshipDay) -> DayMarks {
        _ = file.revision
        return (try? marks(of: day)) ?? DayMarks()
    }

    private func marks(of day: WorshipDay) throws -> DayMarks {
        if let marks = days[day.id] { return marks }
        unreadDays.insert(day.id)
        let marks = try Self.record(of: day.id, in: ModelContext(file.container))?.marks ?? DayMarks()
        days[day.id] = marks
        unreadDays.remove(day.id)
        return marks
    }

    private func isAnythingShown(in marks: DayMarks) -> Bool {
        var summary = Self.summary(of: marks)
        summary.extras.formIntersection(extraEntries.map(\.item.id))
        return !summary.isEmpty
    }

    private func change(_ day: WorshipDay, _ edit: (inout DayMarks) throws -> Void) {
        guard var marks = try? marks(of: day) else {
            file.noteUnreadable()
            return
        }
        save {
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
        file.save({ context in
            try edit()
            for id in unsavedDays {
                guard let marks = days[id] else { continue }
                let record = try Self.record(of: id, in: context) ?? Self.newRecord(of: id, in: context)
                record.marks = marks
            }
            try context.write(unsavedEntries, of: extraEntries, as: ExtraWorshipRecord.self)
            try context.write(unsavedEntries, of: dhikrEntries, as: CustomDhikrRecord.self)
        }, onSaved: {
            unsavedDays = []
            unsavedEntries = []
        })
    }

    private static func summary(of marks: DayMarks) -> DaySummary {
        let tasbeeh: Tasbeeh? = try? decoded(marks.tasbeeh)
        return DaySummary(
            prayers: Set(marks.prayers.compactMap(SakinaPrayer.init)),
            sunnah: Set(marks.sunnah.compactMap(SunnahPrayer.init)),
            extras: Set(marks.extras.compactMap(UUID.init)),
            quranPages: marks.quranPages,
            tasbeeh: tasbeeh ?? Tasbeeh(target: .thirtyThree)
        )
    }

    private static func record(of day: String, in context: ModelContext) throws -> DayRecord? {
        try context.fetch(FetchDescriptor<DayRecord>(predicate: #Predicate { $0.day == day })).first
    }

    private static func newRecord(of day: String, in context: ModelContext) -> DayRecord {
        let record = DayRecord(day: day)
        context.insert(record)
        return record
    }

    private static func countsKey(_ set: AdhkarSetID, after prayer: SakinaPrayer?) -> String {
        guard set == .afterPrayer, let prayer else { return set.rawValue }
        return "\(set.rawValue).\(prayer.rawValue)"
    }

    private static func allCounts(in marks: DayMarks) throws -> [String: [String: Int]] {
        try decoded(marks.adhkarCounts) ?? [:]
    }

    private static func decoded<Value: Decodable>(_ data: Data?) throws -> Value? {
        try data.map { try JSONDecoder().decode(Value.self, from: $0) }
    }
}
