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

    init(_ draft: TaskDraft, editing task: PlannedTask?, services: PlannerServices) {
        self.draft = draft
        self.task = task
        self.services = services
        original = draft
    }

    var hasChanges: Bool {
        draft != original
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
        finishIfSaved(keeping: new)
    }

    func delete() {
        guard !isFinished, let task else { return }
        guard isDeleteAsked else {
            isDeleteAsked = true
            return
        }
        services.delete(task.id)
        finishIfSaved(keeping: task)
    }

    private func finishIfSaved(keeping task: PlannedTask) {
        isDeleteAsked = false
        if services.store.isSaving {
            isFinished = true
            onFinish()
        } else {
            self.task = services.store.task(task.id)
        }
    }

    private func noteMissingTask() {
        guard services.store.isSaving else { return }
        task = nil
        isTaskGone = true
    }
}
