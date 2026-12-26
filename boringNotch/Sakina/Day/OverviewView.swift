import Defaults
import SakinaKit
import SwiftUI

struct OverviewView: View {
    private struct Records: Equatable {
        let today: WorshipDay
        let worship: Int
        let planner: Int
    }

    private struct ShownRecords: Equatable {
        let day: WorshipDay
        let records: Records
        let unreadParts: Set<DayHistory.Part>
    }

    private static let cardsHeight: CGFloat = 112

    let services: PlannerServices
    let dayState: DayNotchState
    let onScrollAreaHover: (Bool) -> Void
    let open: (DayPage) -> Void

    @State private var firstDay: WorshipDay?
    @State private var history: DayHistory?

    private var worship: WorshipServices { .shared }

    var body: some View {
        let today = worship.today
        let day = min(dayState.pastDay ?? today, today)
        let isWorshipSaving = worship.store.isSaving(on: day)
        let isPlannerSaving = services.store.isSaving
        let unreadParts = DayHistory.unreadParts(on: day, worship: worship.store, planner: services.store)
        let records = Records(today: today, worship: worship.store.revision, planner: services.store.revision)
        VStack(spacing: 6) {
            OverviewClock(
                day: day, now: services.now, timeText: services.timeText, isToday: day == today,
                hasEarlierDay: firstDay.map { $0 < day } ?? false,
                isSaving: isWorshipSaving && isPlannerSaving && unreadParts.isEmpty,
                show: show, returnToToday: returnToToday
            )
            ZStack {
                if day == today {
                    TodayCards(
                        services: services, dayState: dayState, day: day, refresh: refresh, open: open
                    )
                } else if let history, history.day == day {
                    HistoryView(
                        history: history, text: services.timeText, onScrollAreaHover: onScrollAreaHover
                    )
                    .id(day)
                } else {
                    Color.clear
                }
            }
            .frame(height: Self.cardsHeight)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear(perform: refresh)
        .onDisappear(perform: dayState.leaveHistory)
        .onChange(of: records, initial: true) {
            firstDay = DayHistory.firstDay(worship: worship.store, planner: services.store, today: today)
        }
        .onChange(of: ShownRecords(day: day, records: records, unreadParts: unreadParts), initial: true) {
            history = day == today ? nil : DayHistory(day, worship: worship.store, planner: services.store)
        }
    }

    private func refresh() {
        worship.refresh()
        services.refresh()
    }

    private func show(_ day: WorshipDay) {
        refresh()
        dayState.showPast(day, today: worship.today)
    }

    private func returnToToday() {
        refresh()
        dayState.leaveHistory()
    }
}

private struct TodayCards: View {
    let services: PlannerServices
    let dayState: DayNotchState
    let day: WorshipDay
    let refresh: () -> Void
    let open: (DayPage) -> Void

    @Default(.focusGoalMinutes) private var goalMinutes

    private var worship: WorshipServices { .shared }

    var body: some View {
        let next = worship.configuration?.scheduler.next(after: worship.now)
        let task = TaskCard(
            services.store.shownTasks(on: services.today, at: services.now, in: services.calendar),
            at: services.now, in: services.calendar
        )
        let habits = services.store.habits(on: day)
        let marked = services.store.markedHabits(on: day)
        let focusSeconds = FocusController.shared.tracker.focusSeconds(on: day)
        let hasReadTasks = services.store.hasReadTasks(on: services.today)
        let hasReadHabits = services.store.hasReadHabits(on: day)
        let hasReadFocus = services.store.hasReadFocus(on: day)
        let nextRedraw = min(services.nextMinute, next?.time ?? .distantFuture)
        VStack(spacing: 6) {
            CardRow(shares: [1.35, 1]) {
                TaskSection(
                    card: task, isRead: hasReadTasks, text: services.timeText, open: openTasks
                )
                PrayerSection(next: next, worship: worship)
            }
            .frame(height: 57)
            CardRow(shares: [1.15, 1, 1]) {
                HabitSection(
                    habits: habits, marked: marked, isRead: hasReadHabits, text: services.timeText,
                    open: openHabits, toggle: toggle
                )
                FocusSection(
                    seconds: hasReadFocus ? focusSeconds : nil, goal: goalMinutes * 60, text: services.timeText
                ) { open(.focus) }
                PlayingSection()
            }
            .frame(height: 49)
        }
        .task(id: nextRedraw) {
            guard (try? await services.wait(until: nextRedraw)) != nil else { return }
            refresh()
        }
    }

    private func openTasks() {
        dayState.returnToToday()
        open(.tasks)
    }

    private func openHabits() {
        dayState.chosenHabit = nil
        open(.habits)
    }

    private func toggle(_ id: Habit.ID) {
        worship.refresh()
        services.store.toggleHabit(id, on: day, today: worship.today)
    }
}

private struct TaskSection: View {
    let card: TaskCard
    let isRead: Bool
    let text: PrayerTimeText
    let open: () -> Void

    var body: some View {
        switch card {
        case .running(let task, let remaining, let progress):
            content(task, status: String(localized: "Now · \(text.timeLeft(remaining)) left"), progress: progress)
        case .next(let task, let start):
            content(task, status: String(localized: "Next at \(text.shortTime(start))"), progress: nil)
        case .nothingLeft:
            if isRead {
                QuietLine(text: "No tasks left today.", action: open)
            } else {
                UnreadableLine(title: DayPage.tasks.title, action: open)
            }
        }
    }

    private func content(_ task: PlannedTask, status: String, progress: Double?) -> some View {
        OverviewCard(
            label: DayPage.tasks.title, value: String(localized: "\(task.name), \(status)"),
            isCurrent: progress != nil, action: open
        ) {
            CardCaption(text: status, tint: progress == nil ? .secondary : .readable(.sakinaGreen))
            Text(task.name)
                .fontWeight(.bold)
            if let progress {
                ProgressTrack(fraction: progress, tint: .visible(.sakinaGreen), height: 4)
                    .padding(.top, 5)
            }
        }
        .tooltip(task.name)
    }
}

private struct PrayerSection: View {
    let next: PrayerEvent?
    let worship: WorshipServices

    var body: some View {
        if let next {
            let text = worship.timeText
            let caption = String(localized: "overview.nextPrayer", defaultValue: "Next prayer")
            let prayer = "\(next.prayer.title) \(text.shortTime(next.time))"
            let minutes = Int((next.time.timeIntervalSince(worship.now) / 60).rounded(.up))
            OverviewCard(
                label: caption,
                value: String(
                    localized: "overview.prayer.spoken",
                    defaultValue: "\(prayer), \(text.length(minutes: minutes)) left"
                ),
                action: openTimes
            ) {
                CardCaption(text: caption)
                Text(prayer)
                    .fontWeight(.bold)
                PrayerCountdown(time: next.time, worship: worship)
            }
        } else if worship.configuration == nil {
            QuietLine(text: "Choose your city", action: SettingsNavigation.shared.showPrayerSettings)
        } else {
            QuietLine(
                text: "Prayer times aren't available for this location.",
                action: SettingsNavigation.shared.showPrayerSettings
            )
        }
    }

    private func openTimes() {
        Defaults[.worshipPage] = .times
        BoringViewCoordinator.shared.currentView = .prayer
    }
}

private struct PrayerCountdown: View {
    private static let redrawDelay: TimeInterval = 0.02

    let time: Date
    let worship: WorshipServices

    var body: some View {
        TimelineView(.periodic(from: nextSecond, by: 1)) { _ in
            Text(worship.timeText.countdown(time.timeIntervalSince(worship.currentDate())))
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(.look(.accent))
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var nextSecond: Date {
        let wait = time.timeIntervalSince(worship.currentDate())
        return .now.addingTimeInterval(wait - wait.rounded(.down) + Self.redrawDelay)
    }
}

private struct HabitSection: View {
    private static let mostCircles = 6

    let habits: [Habit]
    let marked: Set<Habit.ID>
    let isRead: Bool
    let text: PrayerTimeText
    let open: () -> Void
    let toggle: (Habit.ID) -> Void

    var body: some View {
        if !isRead, marked.isDisjoint(with: habits.map(\.id)) {
            UnreadableText(title: DayPage.habits.title)
                .placedAsQuietPart()
        } else if habits.isEmpty {
            QuietLine(text: "No habits yet.", action: SettingsNavigation.shared.showDaySettings)
        } else {
            OverviewCard(
                label: DayPage.habits.title,
                value: text.progress(habits.count { marked.contains($0.id) }, of: habits.count),
                action: open
            ) {}
            .accessibilitySortPriority(1)
            .overlay(alignment: .leading) {
                VStack(alignment: .leading, spacing: 7) {
                    CardCaption(text: DayPage.habits.title)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    circles
                }
                .padding(.horizontal, CardMetrics.padding)
                .lookInk(on: .card)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var circles: some View {
        HStack(spacing: 6) {
            ForEach(habits.prefix(Self.mostCircles)) { habit in
                HabitCircle(habit: habit, isDone: marked.contains(habit.id)) { toggle(habit.id) }
            }
            if habits.count > Self.mostCircles {
                Text((habits.count - Self.mostCircles).formatted(
                    .number.sign(strategy: .always()).locale(text.locale)
                ))
                    .font(.system(size: 11))
                    .foregroundStyle(.look(.secondary))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .lineLimit(1)
    }
}

private struct FocusSection: View {
    let seconds: Int?
    let goal: Int
    let text: PrayerTimeText
    let open: () -> Void

    var body: some View {
        if let seconds {
            let progress = String(localized: "\(text.timeSpent(seconds)) of \(text.timeSpent(goal))")
            OverviewCard(label: DayPage.focus.title, value: progress, action: open) {
                CardCaption(text: DayPage.focus.title)
                Text(progress)
                    .monospacedDigit()
                ProgressTrack(fraction: Double(seconds) / Double(max(goal, 1)), tint: .visible(.focusOrange), height: 4)
                    .padding(.top, 5)
            }
        } else {
            UnreadableLine(title: DayPage.focus.title, action: open)
        }
    }
}

private struct PlayingSection: View {
    @ObservedObject private var music = MusicManager.shared

    var body: some View {
        let name = music.songTitle.isEmpty ? music.artistName : music.songTitle
        if music.isPlaying || music.isConnecting, !name.isEmpty {
            let caption = String(localized: "Now playing")
            OverviewCard(label: caption, value: name, action: openHome) {
                HStack(spacing: 8) {
                    Image(nsImage: music.albumArt)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    VStack(alignment: .leading, spacing: 0) {
                        CardCaption(text: caption)
                        Text(name)
                    }
                }
            }
            .tooltip(name)
        } else {
            QuietLine(text: "Nothing is playing.", action: openHome)
        }
    }

    private func openHome() {
        BoringViewCoordinator.shared.currentView = .home
    }
}
