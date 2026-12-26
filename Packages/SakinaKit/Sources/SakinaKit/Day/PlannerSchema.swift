import Foundation
import SwiftData

typealias PlannerSchema = PlannerSchemaV2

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

enum PlannerMigrations: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [PlannerSchemaV1.self, PlannerSchemaV2.self] }

    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: PlannerSchemaV1.self, toVersion: PlannerSchemaV2.self)]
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
