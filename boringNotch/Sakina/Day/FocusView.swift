import Defaults
import SakinaKit
import SwiftUI

struct FocusView: View {
    let services: PlannerServices

    @Default(.focusMode) private var savedMode
    @Default(.focusLengths) private var savedLengths
    @Default(.focusTimerMinutes) private var timerMinutes
    @Default(.focusGoalMinutes) private var goalMinutes

    private var controller: FocusController { .shared }
    private var worship: WorshipServices { .shared }

    var body: some View {
        let session = controller.tracker.session.flatMap { $0.isOver ? nil : $0 }
        let locked = session.flatMap { $0.phase == .waiting ? nil : $0 }
        let mode = locked?.mode.focusMode ?? savedMode
        let shown = mode == session?.mode.focusMode ? session : nil
        HStack(spacing: 18) {
            FocusRing(session: shown, mode: mode, idleSeconds: idleSeconds(mode, shown), text: services.timeText)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 7) {
                    FocusModePicker(mode: mode, isLocked: locked != nil) { savedMode = $0 }
                    Spacer(minLength: 0)
                    buttons(shown, mode: mode)
                }
                .frame(height: 24)
                ZStack(alignment: .leading) {
                    if let name = shown?.taskName {
                        Text("For: \("\u{2068}\(name)\u{2069}")")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.prayerSecondary)
                            .lineLimit(1)
                            .help(name)
                    } else if mode == .timer, locked == nil {
                        FocusLengthPicker(minutes: $timerMinutes, text: services.timeText)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 22)
                progress
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { worship.refresh() }
    }

    private func idleSeconds(_ mode: FocusMode, _ session: FocusSession?) -> TimeInterval {
        let minutes = switch (mode, session?.mode) {
        case (_, .pomodoro(let lengths)): lengths.focus
        case (.pomodoro, _): savedLengths.focus
        case (.timer, _): timerMinutes
        case (.stopwatch, _): 0
        }
        return TimeInterval(minutes * 60)
    }

    @ViewBuilder
    private func buttons(_ session: FocusSession?, mode: FocusMode) -> some View {
        if let session, session.phase != .waiting {
            if session.isPaused {
                NotchAlertButton(title: Text("Resume")) { controller.change { $0.resume() } }
            } else {
                NotchAlertButton(title: Text("Pause")) { controller.change { $0.pause() } }
            }
        } else {
            NotchAlertButton(title: Text("Start focus"), isProminent: true) { start(session, mode: mode) }
        }
        if session != nil {
            NotchAlertButton(title: Text("End")) { controller.change { $0.end() } }
        }
    }

    private func start(_ waiting: FocusSession?, mode: FocusMode) {
        switch mode {
        case .pomodoro where waiting != nil: controller.startNextFocus()
        case .pomodoro: controller.startFocus(for: nil)
        case .timer: controller.change { $0.start(.timer(minutes: timerMinutes), taskName: nil) }
        case .stopwatch: controller.change { $0.start(.stopwatch, taskName: nil) }
        }
    }

    private var progress: some View {
        let text = services.timeText
        let days = worship.clock.lastDays(7, at: worship.now).map {
            FocusDay(id: $0, seconds: controller.tracker.focusSeconds(on: $0))
        }
        let today = days.last?.seconds ?? 0
        let goal = goalMinutes * 60
        let isSaving = services.store.isSaving
        return HStack(alignment: .bottom, spacing: 16) {
            VStack(alignment: .leading, spacing: 0) {
                if isSaving {
                    Text("Daily goal")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.prayerSecondary)
                } else {
                    NotSavingText(text: "Focus time isn't being saved right now.")
                }
                Text("\(text.timeSpent(today)) of \(text.timeSpent(goal))")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                ProgressTrack(fraction: Double(today) / Double(max(goal, 1)), tint: .dayFocus, height: 4)
                    .padding(.top, 5)
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            FocusWeekView(days: days, goal: goal, text: text)
                .frame(width: 150)
        }
    }
}

private struct FocusRing: View {
    private static let size: CGFloat = 104
    private static let lineWidth: CGFloat = 6

    let session: FocusSession?
    let mode: FocusMode
    let idleSeconds: TimeInterval
    let text: PrayerTimeText

    var body: some View {
        FocusTicks(session: session) {
            let now = FocusController.shared.now
            ring(session.flatMap { $0.phase == .waiting ? nil : $0 }, at: now)
        }
        .frame(width: Self.size, height: Self.size)
    }

    private func ring(_ session: FocusSession?, at now: NotchMoment) -> some View {
        let time = text.playbackTime(session?.shownSeconds(at: now) ?? idleSeconds)
        return ZStack {
            Circle()
                .strokeBorder(Color.prayerControl, lineWidth: Self.lineWidth)
            Circle()
                .inset(by: Self.lineWidth / 2)
                .trim(from: 0, to: session?.shareLeft(at: now) ?? 0)
                .stroke(Color.dayFocus, lineWidth: Self.lineWidth)
                .rotationEffect(.degrees(-90))
                .environment(\.layoutDirection, .leftToRight)
            VStack(spacing: 0) {
                Text(time)
                    .font(.system(size: 23, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.6)
                    .environment(\.layoutDirection, .leftToRight)
                if let caption {
                    Text(caption)
                        .font(.system(size: 10))
                        .foregroundStyle(Color.prayerSecondary)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, Self.lineWidth + 8)
        }
        .opacity(session?.dimming ?? 1)
        .accessibilityElement()
        .accessibilityLabel(session?.spokenName ?? mode.title)
        .accessibilityValue([caption, time].compactMap(\.self).joined(separator: " "))
        .accessibilityAddTraits([.isStaticText, .updatesFrequently])
    }

    private var caption: String? {
        guard mode == .pomodoro else { return nil }
        return switch session?.phase {
        case .shortBreak: String(localized: "Break")
        case .longBreak: String(localized: "Long break")
        case .focus, .waiting, nil:
            String(localized: "Focus \(text.number(session?.round ?? 1)) of \(text.number(FocusSession.rounds))")
        }
    }
}

private struct FocusModePicker: View {
    let mode: FocusMode
    let isLocked: Bool
    let choose: (FocusMode) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(FocusMode.allCases, id: \.self) { choice in
                let isChosen = choice == mode
                Button {
                    choose(choice)
                } label: {
                    Text(choice.title)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isChosen ? .white : Color.prayerSecondary)
                        .padding(.horizontal, 11)
                        .frame(height: 20)
                        .background(isChosen ? Color.prayerControl : .clear, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(isLocked && !isChosen)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .lineLimit(1)
        .fixedSize()
        .padding(2)
        .background(Color.prayerCard, in: Capsule())
    }
}

private struct FocusLengthPicker: View {
    private static let usualLengths = [5, 10, 15, 25, 45, 60]
    private static let range = 1...180

    @Binding var minutes: Int
    let text: PrayerTimeText

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Self.usualLengths, id: \.self) { length in
                Button {
                    minutes = length
                } label: {
                    Text(text.number(length))
                        .chip(isChosen: length == minutes)
                }
                .accessibilityLabel(text.length(minutes: length))
                .accessibilityAddTraits(length == minutes ? .isSelected : [])
            }
            Spacer(minLength: 0)
            stepButton("minus", label: "One minute less", by: -1)
            Text("\(text.number(minutes)) min")
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: 50)
                .accessibilityHidden(true)
            stepButton("plus", label: "One minute more", by: 1)
        }
        .font(.system(size: 11.5))
        .buttonStyle(.plain)
        .lineLimit(1)
    }

    private func stepButton(_ symbol: String, label: LocalizedStringKey, by step: Int) -> some View {
        Button {
            minutes = min(max(minutes + step, Self.range.lowerBound), Self.range.upperBound)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 20, height: 20)
                .background(Color.prayerControl, in: Circle())
                .contentShape(Circle())
        }
        .buttonRepeatBehavior(.enabled)
        .disabled(!Self.range.contains(minutes + step))
        .accessibilityLabel(label)
        .accessibilityValue(text.length(minutes: minutes))
    }
}

private extension FocusSession {
    func shareLeft(at now: NotchMoment) -> Double {
        guard let remaining = remaining(at: now), let phaseLength, phaseLength > 0 else { return 1 }
        return min(max(remaining / phaseLength, 0), 1)
    }
}
