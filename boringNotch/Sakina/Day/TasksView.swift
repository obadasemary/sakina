import SakinaKit
import SwiftUI

struct TasksView: View {
    let services: PlannerServices
    let dayState: DayNotchState
    let onScrollAreaHover: (Bool) -> Void

    var body: some View {
        let day = dayState.chosenDay ?? services.today
        let tasks = services.store.shownTasks(on: day, at: services.now, in: services.calendar)
        let isSaving = services.store.isSaving
        VStack(spacing: 6) {
            header(day, isSaving: isSaving)
            if !tasks.isEmpty {
                TaskList(tasks: tasks, services: services, onScrollAreaHover: onScrollAreaHover)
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
        .task {
            while !Task.isCancelled {
                let second = services.now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 60)
                try? await Task.sleep(for: .seconds(60 - second))
                services.refresh()
            }
        }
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
                NotSavingText()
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

    private func newTask(on day: CivilDay) {}
}

private struct TaskList: View {
    let tasks: [PlannedTask]
    let services: PlannerServices
    let onScrollAreaHover: (Bool) -> Void

    @State private var isScrollable = false

    var body: some View {
        let calendar = services.calendar
        let text = services.timeText
        ScrollArea(onOverflowChange: { isScrollable = $0 }) {
            VStack(spacing: 6) {
                ForEach(tasks) { task in
                    let interval = task.interval(in: calendar)
                    TaskRow(
                        task: task,
                        time: "\(text.shortTime(interval.start)) – \(text.shortTime(interval.end))",
                        timeLeft: task.isRunning(at: services.now, in: calendar)
                            ? text.timeLeft(interval.end.timeIntervalSince(services.now)) : nil,
                        toggle: { services.setDone(!task.isDone, task.id) }
                    )
                }
            }
        }
        .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
    }
}

private struct TaskRow: View {
    let task: PlannedTask
    let time: String
    let timeLeft: String?
    let toggle: () -> Void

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
                Text(task.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(task.isDone ? Color.prayerSecondary : .white)
                    .help(task.name)
                    .frame(maxWidth: .infinity, alignment: .leading)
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
