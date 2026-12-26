import Foundation
import Observation
import SakinaKit

@MainActor
@Observable
final class TaskEntry {
    let services: PlannerServices
    var draft: TaskDraft {
        didSet {
            guard draft != oldValue else { return }
            isDeleteAsked = false
            isRefused = false
        }
    }
    private(set) var task: PlannedTask?
    private(set) var isDeleteAsked = false
    private(set) var isTaskGone = false
    private(set) var isRefused = false

    @ObservationIgnored var onFinish: () -> Void = {}
    @ObservationIgnored private var isFinished = false
    private let original: TaskDraft
    private let startedAsEdit: Bool

    init(_ draft: TaskDraft, editing task: PlannedTask?, services: PlannerServices) {
        self.draft = draft
        self.task = task
        self.services = services
        original = draft
        startedAsEdit = task != nil
    }

    var hasChanges: Bool {
        draft != original || (startedAsEdit && task == nil)
    }

    func save() {
        guard !isFinished, draft.isValid else { return }
        isRefused = false
        var saved: PlannedTask?
        if let task {
            saved = services.store.task(task.id)
            guard saved != nil else {
                noteMissing(task)
                return
            }
        }
        guard let new = draft.task(replacing: saved) else { return }
        services.save(new)
        isTaskGone = false
        finish(new.id, ifStoredAs: new)
    }

    func delete() {
        guard !isFinished, let task else { return }
        guard isDeleteAsked else {
            isDeleteAsked = true
            return
        }
        isRefused = false
        services.delete(task.id)
        finish(task.id, ifStoredAs: nil)
    }

    private func finish(_ id: UUID, ifStoredAs expected: PlannedTask?) {
        isDeleteAsked = false
        if services.store.isSaved(expected, as: id) {
            isFinished = true
            onFinish()
        } else {
            task = services.store.task(id)
            isRefused = true
        }
    }

    private func noteMissing(_ missing: PlannedTask) {
        guard services.store.isSaved(nil, as: missing.id) else {
            isRefused = true
            return
        }
        task = nil
        isTaskGone = true
    }
}
