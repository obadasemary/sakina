import Foundation
import SwiftData

typealias PlannerSchema = PlannerSchemaV3

enum PlannerSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] { [TaskRecord.self] }

    @Model final class TaskRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var day: String
        var startMinute: Int
        var minutes: Int
        var isDone: Bool

        init(_ task: PlannedTask) {
            id = task.id
            name = task.name
            day = task.day.id
            startMinute = task.startMinute
            minutes = task.minutes
            isDone = task.isDone
        }
    }
}

enum PlannerSchemaV2: VersionedSchema {
    typealias TaskRecord = PlannerSchemaV1.TaskRecord

    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] { [TaskRecord.self, FocusRecord.self, FocusStateRecord.self] }

    @Model final class FocusRecord {
        @Attribute(.unique) var id: UUID
        var day: String
        var startedAt: Date
        var seconds: Int
        var taskName: String?

        init(_ stretch: FocusSession.Stretch, on day: WorshipDay) {
            id = stretch.id
            self.day = day.id
            startedAt = stretch.startedAt
            seconds = stretch.seconds
            taskName = stretch.taskName
        }
    }

    @Model final class FocusStateRecord {
        @Attribute(.unique) var id: Int
        var data: Data

        init(_ data: Data) {
            id = 0
            self.data = data
        }
    }
}

enum PlannerSchemaV3: VersionedSchema {
    typealias TaskRecord = PlannerSchemaV2.TaskRecord
    typealias FocusRecord = PlannerSchemaV2.FocusRecord
    typealias FocusStateRecord = PlannerSchemaV2.FocusStateRecord

    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] { PlannerSchemaV2.models + [HabitRecord.self, HabitDayRecord.self] }

    @Model final class HabitRecord {
        @Attribute(.unique) var id: UUID
        var name: String
        var color: String
        var position: Int
        var addedOn: String
        var hiddenFrom: String?

        init(_ entry: ListEntry<Habit>) {
            id = entry.item.id
            name = entry.item.name
            color = entry.item.color.rawValue
            position = entry.position
            addedOn = entry.addedOn
            hiddenFrom = entry.hiddenFrom
        }
    }

    @Model final class HabitDayRecord {
        @Attribute(.unique) var day: String
        var habits: [String]

        init(day: String, habits: [String]) {
            self.day = day
            self.habits = habits
        }
    }
}

enum PlannerMigrations: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [PlannerSchemaV1.self, PlannerSchemaV2.self, PlannerSchemaV3.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: PlannerSchemaV1.self, toVersion: PlannerSchemaV2.self),
            .lightweight(fromVersion: PlannerSchemaV2.self, toVersion: PlannerSchemaV3.self),
        ]
    }
}

extension PlannerSchema.TaskRecord {
    var task: PlannedTask {
        get {
            PlannedTask(
                id: id, name: name, day: CivilDay(id: day),
                startMinute: startMinute, minutes: minutes, isDone: isDone
            )
        }
        set {
            name = newValue.name
            day = newValue.day.id
            startMinute = newValue.startMinute
            minutes = newValue.minutes
            isDone = newValue.isDone
        }
    }
}

extension PlannerSchema.HabitRecord: ListRecord {
    private var shownColor: HabitColor { HabitColor(rawValue: color) ?? .blue }

    var entry: ListEntry<Habit> {
        get {
            ListEntry(
                item: Habit(id: id, name: name, color: shownColor),
                position: position, addedOn: addedOn, hiddenFrom: hiddenFrom
            )
        }
        set {
            name = newValue.item.name
            if newValue.item.color != shownColor {
                color = newValue.item.color.rawValue
            }
            position = newValue.position
            hiddenFrom = newValue.hiddenFrom
        }
    }
}
