import Foundation
import Observation
import SakinaKit

@MainActor
@Observable
final class TaskEntry {
    let services: PlannerServices
    var draft: TaskDraft {
        didSet { isDeleteAsked = false }
    }
    private(set) var task: PlannedTask?
    private(set) var isDeleteAsked = false
    private(set) var isTaskGone = false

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
        var saved: PlannedTask?
        if let task {
            saved = services.store.task(task.id)
            guard saved != nil else {
                noteMissingTask()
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
        services.delete(task.id)
        finish(task.id, ifStoredAs: nil)
    }

    private func finish(_ id: UUID, ifStoredAs expected: PlannedTask?) {
        isDeleteAsked = false
        let isSaving = services.store.isSaving
        let stored = services.store.task(id)
        if isSaving, stored == expected {
            isFinished = true
            onFinish()
        } else {
            task = stored
        }
    }

    private func noteMissingTask() {
        guard services.store.isSaving else { return }
        task = nil
        isTaskGone = true
    }
}
