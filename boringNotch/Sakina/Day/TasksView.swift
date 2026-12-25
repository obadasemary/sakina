import SakinaKit
import SwiftUI

struct TasksView: View {
    let services: PlannerServices
    let dayState: DayNotchState
    let onScrollAreaHover: (Bool) -> Void

    @EnvironmentObject private var notch: BoringViewModel

    var body: some View {
        let day = dayState.chosenDay ?? services.today
        let tasks = services.store.shownTasks(on: day, at: services.now, in: services.calendar)
        let isSaving = services.store.isSaving
        let nextRedraw = nextRedraw(for: tasks)
        VStack(spacing: 6) {
            header(day, isSaving: isSaving)
            if !tasks.isEmpty {
                TaskList(tasks: tasks, services: services, edit: edit, onScrollAreaHover: onScrollAreaHover)
                    .id(day)
            } else if isSaving {
                Text("No tasks on this day.")
                    .font(.system(size: 12))
                    .foregroundStyle(Color.prayerSecondary)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear { services.refresh() }
        .task(id: nextRedraw) {
            guard let nextRedraw, (try? await services.wait(until: nextRedraw)) != nil else { return }
            services.refresh()
        }
    }

    private func nextRedraw(for tasks: [PlannedTask]) -> Date? {
        let now = services.now
        if tasks.contains(where: { $0.isRunning(at: now, in: services.calendar) }) {
            let seconds = now.timeIntervalSinceReferenceDate
            return Date(timeIntervalSinceReferenceDate: (seconds / 60).rounded(.down) * 60 + 60)
        }
        return tasks.filter { !$0.isDone }.map { $0.interval(in: services.calendar).start }.filter { $0 > now }.min()
    }

    private func header(_ day: CivilDay, isSaving: Bool) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                arrow("chevron.backward", label: "Previous day") { show(day.adding(-1)) }
                Text(services.timeText.day(day.start(in: services.calendar)))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 162)
                arrow("chevron.forward", label: "Next day") { show(day.adding(1)) }
            }
            Spacer(minLength: 0)
            if !isSaving {
                NotSavingText(text: .tasksNotSaving)
            }
            Button {
                newTask(on: day)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .semibold))
                    Text("New task")
                        .font(.system(size: 12))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 22)
                .background(Color.prayerControl, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .lineLimit(1)
        .frame(height: 22)
    }

    private func arrow(_ symbol: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color.prayerSecondary)
                .frame(width: 18, height: 18)
                .background(Color.prayerControl, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func show(_ day: CivilDay) {
        dayState.show(day, today: services.today)
    }

    private func newTask(on day: CivilDay) {
        TaskEntryPanel.show(services.draft(on: day), on: screen)
    }

    private func edit(_ task: PlannedTask) {
        TaskEntryPanel.show(TaskDraft(task), editing: task, on: screen)
    }

    private var screen: NSScreen? {
        notch.screenUUID.flatMap(NSScreen.screen(withUUID:))
    }
}

extension LocalizedStringKey {
    static var tasksNotSaving: LocalizedStringKey { "Tasks aren't being saved right now." }
}

private struct TaskList: View {
    private static let firstRows = 3

    let tasks: [PlannedTask]
    let services: PlannerServices
    let edit: (PlannedTask) -> Void
    let onScrollAreaHover: (Bool) -> Void

    @State private var isScrollable = false
    @State private var isInPlace = false
    @State private var placing: Task<Void, Never>?

    var body: some View {
        let calendar = services.calendar
        let text = services.timeText
        ScrollViewReader { proxy in
            ScrollArea(fadesTop: true, onOverflowChange: { isScrollable = $0 }) {
                VStack(spacing: 6) {
                    ForEach(tasks) { task in
                        let interval = task.interval(in: calendar)
                        TaskRow(
                            task: task,
                            time: text.range(from: interval.start, to: interval.end),
                            timeLeft: task.isRunning(at: services.now, in: calendar)
                                ? text.timeLeft(interval.end.timeIntervalSince(services.now)) : nil,
                            toggle: { services.setDone(!task.isDone, task.id) },
                            edit: { edit(task) }
                        )
                    }
                }
            }
            .onAppear {
                services.refresh()
                showRunningTask(with: proxy)
            }
            .onGeometryChange(for: CGFloat.self) { page in
                page.frame(in: .global).height
            } action: { _ in
                showRunningTaskOnceSettled(with: proxy)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSScrollView.didLiveScrollNotification)) { _ in
                isInPlace = true
            }
            .onDisappear { placing?.cancel() }
        }
        .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
    }

    private func showRunningTaskOnceSettled(with proxy: ScrollViewProxy) {
        guard !isInPlace else { return }
        placing?.cancel()
        placing = Task {
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled, !isInPlace else { return }
            isInPlace = true
            showRunningTask(with: proxy)
        }
    }

    private func showRunningTask(with proxy: ScrollViewProxy) {
        guard let index = tasks.firstIndex(where: { $0.isRunning(at: services.now, in: services.calendar) }),
              index >= Self.firstRows else { return }
        proxy.scrollTo(tasks[index].id, anchor: .center)
    }
}

private struct TaskRow: View {
    let task: PlannedTask
    let time: String
    let timeLeft: String?
    let toggle: () -> Void
    let edit: () -> Void

    var body: some View {
        let isRunning = timeLeft != nil
        HStack(spacing: 0) {
            Button(action: toggle) {
                MarkCircle(isMarked: task.isDone)
                    .padding(.leading, 10)
                    .padding(.trailing, 9)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.name)
            .accessibilityValue(task.isDone ? "Marked" : "Not marked")
            HStack(spacing: 9) {
                Text(time)
                    .font(.system(size: 11))
                    .monospacedDigit()
                    .foregroundStyle(isRunning ? Color.prayerGreen : Color.prayerSecondary)
                    .frame(width: 104, alignment: .leading)
                Button(action: edit) {
                    Text(task.name)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(task.isDone ? Color.prayerSecondary : .white)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(task.name)
                if let timeLeft {
                    Text("Now · \(timeLeft) left")
                        .font(.system(size: 11))
                        .monospacedDigit()
                        .foregroundStyle(Color.prayerGreen)
                        .fixedSize()
                }
            }
            .accessibilityElement(children: .combine)
        }
        .lineLimit(1)
        .padding(.trailing, 10)
        .frame(height: 21)
        .background {
            if isRunning {
                RoundedRectangle(cornerRadius: 9)
                    .fill(Color.prayerCurrent)
                    .strokeBorder(Color.prayerGreen.opacity(0.5))
            }
        }
    }
}
