import Foundation
import SwiftData

typealias PlannerSchema = PlannerSchemaV1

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
