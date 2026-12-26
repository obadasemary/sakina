# Sakina Phase 4c: Focus Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Pomodoro, timer and stopwatch with a daily goal, shown beside the camera while they run, with no more than a minute of focus lost to a crash.

**Architecture:** `FocusSession` in `SakinaKit` is a pure value that is told the time and answers with what happened. `FocusTracker`, also in `SakinaKit`, joins it to `PlannerStore` and decides which day a session belongs to. `FocusController` in the app owns the one system timer, listens for sleep and quitting, and posts to `NotchSlotController`.

**Tech Stack:** Swift 6 package, SwiftUI, SwiftData, Observation, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase4-day-design.md`; the closed notch: `2026-12-24-sakina-notch-slot-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase4-day.html`, sections 1, 7 and 9

## Before starting

- 4b is merged. Work on a new branch `feature/phase4c-focus` from `origin/main`.
- Compare every name under "Consumes" with the merged code, and correct this plan in its own commit before Task 1.
- `PlannerSchemaV1` and `Fixtures/Planner-1.0.0.store` are frozen. If a test needs either changed, the code is wrong.

## Global Constraints

- Rules and storage go in `Packages/SakinaKit/Sources/SakinaKit/Day/`, app code in `boringNotch/Sakina/Day/`. No upstream file changes in this part.
- One session at a time.
- Pomodoro: 25 minutes of focus, 5 of break, 15 after the fourth focus. A break starts by itself; the next focus waits for a click. Timer: 5, 10, 15, 25, 45 or 60 minutes, or any length up to 3 hours.
- Focus phases, timers and the stopwatch count. Breaks, pauses, time asleep and time with the app closed never do. Less than 60 seconds is not kept.
- Pomodoro and stopwatch pause on sleep and on quitting. A timer follows the clock through both.
- Time that passes is measured with `NotchMoment.awakeTime`, so changing the clock does not change focus time. Only a timer's end uses `date`.
- Focus belongs to the Fajr-to-Fajr day in which it started, through `WorshipClock`. With no location the day changes at midnight.
- The countdown redraws once a second, and only while it is visible.
- Sound when time is up is on by default. Never during an adhan, and it never pauses music.
- No percentage, no red, and no alert for reaching the goal.
- Colors come from `Color.prayer…` and one new `Color.dayFocus` (the mockup's orange). Digits and times come from `PrayerTimeText`. In Arabic, no middle dot beside a digit.
- Every new text has `en` and `ar` values in `boringNotch/Localizable.xcstrings`, copied from the mockup's `T` where it has them.
- Animations go through `NotchMotion`, so Reduce Motion is honored.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. Arabic check: `python3 scripts/localization/check_arabic.py`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. 20 GiB free first, and one build at a time on this Mac.
- Never write in `build/trial`, and never open a second Sakina with a visible window. Views are checked with the off-screen harness, which is never committed.
- No sound, clock change, sleep or lock during development.

## Review Focus

1. **The lid is closed for ten minutes during a 25 minute timer.** It ends at the time first promised, and only 15 minutes count as focus. Pinned in Task 1.
2. **The Mac loses power during a stopwatch.** After launch it is paused, with at most a minute missing. Pinned in Task 2.
3. **A session starts at 04:50 and ends after Fajr.** All of it belongs to the day that was ending. A session paused before Fajr and resumed after it is different: what it counted before stays on the old day, and the rest belongs to the new one. Pinned in Task 2.
4. **The clock is moved by an hour during a Pomodoro.** The time left does not change. Pinned in Task 1.
5. **A timer runs out during the adhan.** Its alert comes after the adhan if that is within ten minutes, and not at all otherwise. Pinned in Task 3.

## Files

| File | Responsibility |
|---|---|
| `SakinaKit/Day/FocusSession.swift` | The rules of the three modes |
| `SakinaKit/Day/FocusTracker.swift` | Session, day and store together; restoring after a quit or crash |
| `SakinaKit/Day/PlannerSchema.swift` | Adds V2 and the migration plan |
| `SakinaKit/Notch/DayActivities.swift` | Adds the timer and the time-is-up requests |
| `boringNotch/Sakina/Day/FocusController.swift` | System timer, sleep, quitting, posts, sound |
| `boringNotch/Sakina/Day/FocusView.swift`, `FocusWeekView.swift` | The page |
| `boringNotch/Sakina/Day/FocusTimerActivity.swift`, `FocusFinishedActivity.swift` | The closed notch |

---

### Task 1: The three modes

**Files:**
- Create: `Day/FocusSession.swift`
- Modify: `Prayer/PrayerTimeText.swift`
- Test: `FocusSessionTests.swift`, `PrayerTimeTextTests.swift`

**Interfaces:**
- Consumes: `NotchMoment` (`date`, `awakeTime`).
- Produces:
```swift
public struct FocusLengths: Codable, Equatable, Sendable {
    public var focus, shortBreak, longBreak: Int                   // minutes
    public init(focus: Int = 25, shortBreak: Int = 5, longBreak: Int = 15)
}
public struct FocusSession: Codable, Equatable, Sendable {
    public enum Mode: Codable, Equatable, Sendable { case pomodoro(FocusLengths), timer(minutes: Int), stopwatch }
    public enum Phase: String, Codable, Sendable { case focus, shortBreak, longBreak, waiting }
    public enum Ending: Equatable, Sendable { case focus, shortBreak, longBreak, timer }
    public struct Stretch: Codable, Equatable, Sendable {          // one focus phase, timer or stopwatch
        public let id: UUID
        public let startedAt: Date
        public let taskName: String?
        public internal(set) var seconds: Int
    }
    public struct Event: Equatable, Sendable {
        public let ending: Ending
        public let at: Date
        public let stretch: Stretch?                               // nil when a break ended
    }
    public let mode: Mode
    public let taskName: String?
    public private(set) var phase: Phase
    public private(set) var round: Int                             // 1...4
    public private(set) var isPaused: Bool

    public init(_ mode: Mode, taskName: String? = nil, at now: NotchMoment)
    public func stretch(at now: NotchMoment) -> Stretch?           // nil in a break or while waiting
    public func remaining(at now: NotchMoment) -> TimeInterval?    // nil for the stopwatch and while waiting
    public func elapsed(at now: NotchMoment) -> TimeInterval       // of this phase, pauses left out
    public func nextChange(at now: NotchMoment) -> TimeInterval?   // nil when paused, waiting or a stopwatch
    public mutating func pause(at now: NotchMoment)
    public mutating func resume(at now: NotchMoment)
    public mutating func startNextFocus(at now: NotchMoment)
    public mutating func sleep(at now: NotchMoment)
    public mutating func advance(to now: NotchMoment) -> [Event]   // also called on wake
    public var isOver: Bool { get }                                // a timer that has ended
}
extension PrayerTimeText { public func shortCountdown(_ interval: TimeInterval) -> String }   // "24:10", "1:02:03"
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func fourRoundsThenALongBreak()             // 25, 5, wait, 25, 5, wait, 25, 5, wait, 25, 15, wait -> round 1
@Test func aBreakStartsByItselfAndFocusWaits()
@Test func aLateWakeUpStillEndsAtTheRightMoment() // advanced 3 s late: focus has 1500 s, the break has 297 left
@Test func pausesDoNotCount()                     // 10 min, pause 7, resume 15 -> ends, 1500 s
@Test func aPomodoroPausesForSleep()              // sleep after 10 min, wake an hour later: paused, 15 min left
@Test func aStopwatchPausesForSleep()
@Test func aTimerFollowsTheClockThroughSleep()    // 25 min, slept from 10 to 20: ends at 25 on the clock, 900 s
@Test func aTimerThatEndedDuringSleepReportsWhen()// event.at is its own end, not the time of waking
@Test func aPausedTimerDoesNotRunDuringSleep()    // paused with 10 min left, slept an hour: 10 min left
@Test func changingTheClockKeepsTheTimeLeft()     // date + 3600 with the same awakeTime step: Pomodoro and stopwatch unchanged
@Test func newLengthsWaitForTheNextSession()      // the session keeps the lengths it started with
@Test func aStopwatchHasNoEnd()
@Test func shortCountdownInBothLanguages()        // 1450 -> "24:10" / "٢٤:١٠"; 3723 -> "1:02:03" / "١:٠٢:٠٣"
```
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** A running phase keeps the seconds counted so far and the `awakeTime` it last counted from. A timer also keeps the date of its end. A pause clears that date and `resume` sets a new one from the time left.
- [ ] **Step 4: Run all package tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Add the rules of Pomodoro, timer and stopwatch".

### Task 2: Records, the second schema and the tracker

**Files:**
- Create: `Day/FocusTracker.swift`
- Modify: `Day/PlannerSchema.swift`, `Day/PlannerStore.swift`
- Test: `FocusTrackerTests.swift`, `PlannerStoreTests.swift`, `StoreFixtureTests.swift`

**Interfaces:**
- Consumes: Task 1, `StoreFile`, and `WorshipDay.adding` and `WorshipClock.lastDays(_:at:)`, which Task 1 added early for 4d.
- Produces:
```swift
extension PlannerStore {
    public func focusSeconds(on day: WorshipDay) -> Int
    func save(_ stretch: FocusSession.Stretch?, _ saved: SavedFocusSession?, on day: WorshipDay)
    var savedSession: SavedFocusSession? { get }
}
struct SavedFocusSession: Codable, Equatable { var session: FocusSession; var day: String; var savedAt: Date; var awakeTime: TimeInterval }   // day of the running stretch; both halves of the moment it was saved

@MainActor @Observable public final class FocusTracker {
    public private(set) var session: FocusSession?
    public init(store: PlannerStore, clock: @escaping () -> WorshipClock, now: @escaping () -> NotchMoment)
    public func start(_ mode: FocusSession.Mode, taskName: String?)
    public func pause(), resume(), startNextFocus(), end()
    public func sleep()
    public func quit()
    public func advance() -> [FocusSession.Event]
    public func restore() -> [FocusSession.Event]                // once, at launch
    public func focusSeconds(on day: WorshipDay) -> Int          // saved, plus what is running
    public var nextWake: TimeInterval? { get }                   // the phase's end or the next minute's save
    public var canStartFocus: Bool { get }                       // no session, or one that is waiting
}
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func phase4bStoreGainsFocusAndKeepsItsTasks()       // the Planner-1.0.0 fixture: every task equal, a stretch saved, reopened: both
@Test func aNewStoreOpensAtVersion2()

@Test func aSessionBelongsToTheDayItStartedIn()           // 04:50 to 05:15 with Fajr at 05:00
@Test func lessThanAMinuteIsNotKept()                     // 59 s no, 60 s yes; a session of 59 s leaves no record
@Test func aCrashLosesAtMostAMinute()                     // 10:30 elapsed, a new tracker on the same file: 600 s, paused; the same when awakeTime starts again near zero, as after a restart
@Test func aSavedSessionThatCannotBeReadIsDropped()       // no session, stretches kept, isSaving stays true
@Test func quittingLosesNothing()
@Test func aTimerThatEndedWhileClosedIsReported()         // ended 9 min ago: one event; 11 min ago: none; both saved
@Test func aTimerThatEndedLongAgoInSleepIsQuiet()         // advance() on wake: 9 min ago one event, 11 min ago none; both saved
@Test func aTimerStillRunningAfterALaunchGoesOn()         // time closed is not counted as focus
@Test func breaksAreNotCounted()
@Test func endingEarlyKeepsWhatWasDone()
@Test func todayIncludesTheRunningSession()
@Test func aWaitingPomodoroGivesWayToANewOne()            // canStartFocus true while waiting, false while running or paused
@Test func withoutASessionThereIsNoNextWake()             // also paused and waiting
@Test func aFailedSaveIsRepeatedWithTheNextOne()
```
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** `PlannerSchemaV2` is 2.0.0: `PlannerSchemaV1.TaskRecord` unchanged, plus `FocusRecord` (`id` unique, `day`, `startedAt`, `seconds`, `taskName`) and `FocusStateRecord` (`id` unique and always 0, `data`). `PlannerMigrations` has one lightweight stage from V1 to V2; this shape was tried on 2026-12-25 and keeps the old rows. The task's name is stored, not its id, so deleting a task leaves its focus readable. While a session runs, the tracker saves the stretch and the session together, in one save, once a minute. A stretch replaces the one with the same id, and under 60 seconds it is not written. A nil session clears the saved one. `advance` and `restore` both leave out an event older than ten minutes. `restore` calls `sleep(at:)` with the saved moment and then `advance(to:)` with the new one. The events that `advance` returns are stored no later than the session, because the session forgets them. The day is chosen when a stretch starts, and each focus phase of a Pomodoro is its own stretch: one that starts after Fajr belongs to the new day.
- [ ] **Step 4: Run all package tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Keep focus time through quitting and crashes".

### Task 3: What the closed notch is asked to show

**Files:**
- Modify: `Notch/DayActivities.swift`
- Test: `DayActivitiesTests.swift`

**Interfaces:**
- Produces (phase 7 reads both ids):
```swift
extension NotchActivityID { public static let focusTimer: Self, focusFinished: Self }
extension NotchRequest {
    public static func focusTimer(_ session: FocusSession?) -> NotchRequest?   // nil without a session or while waiting
    public static func focusFinished(at end: Date) -> NotchRequest
}
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func aRunningTimerSharesTheWingsWithMusic()    // breaks too: layout.wings == .music, sharedTimer == .focusTimer
@Test func aPausedTimerShowsOnlyWithoutMusic()       // music playing: no sharedTimer; none: wings == .focusTimer
@Test func aWaitingPomodoroShowsNothing()
@Test func timeIsUpWaitsTenMinutesForTheAdhan()      // adhan ends after 9 min: shown; after 11: ended(.waitedTooLong)
@Test func timeIsUpAndATaskComeInOrder()             // both timely: first posted, first shown, neither lost
```
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** Timer: `timer`, wings, `.untilWithdrawn`, `.wait(until: nil)`, `.unlessNotchHidden`, `isActive` false when paused. Finished: `timely`, wings, row and header, `.seconds(30)`, `.wait(until: end + 600)`, `.always`, `blocksHoverOpen: true`.
- [ ] **Step 4: Run all package tests.** Expected: PASS. **Step 5: Commit** "Describe the timer and time-is-up requests".

### Task 4: The controller and the closed notch

**Files:**
- Create: `Day/FocusController.swift`, `Day/FocusTimerActivity.swift`, `Day/FocusFinishedActivity.swift`
- Modify: `Notch/Activities/NotchActivities.swift`, `Day/TaskAlertActivity.swift`, `Settings/SakinaDefaults.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: Tasks 1 to 3; 4b's `TimelyAlertWings`, `TimelyAlertRow`, `TimelyAlertHeader`, `AlertSoundRule`, `AlertSound`, `NotificationCenter.observe`.
- Produces:
```swift
@MainActor @Observable final class FocusController {
    static let shared: FocusController
    let tracker: FocusTracker
    private(set) var finished: FocusSession.Event?
    func start()
    func startFocus(for taskName: String?)          // a Pomodoro with the lengths from Settings
}
```
Defaults: `focusLengths` (`FocusLengths()`), `focusSound` (`true`), `focusGoalMinutes` (`120`), `focusMode` (last used), `focusTimerMinutes` (`25`).

- [ ] **Step 1: Build the controller.** One timer, set to `tracker.nextWake`, none when that is nil. It listens for sleep, wake, a clock change and `NSApplication.willTerminateNotification`, which calls `quit()`. After every change it posts or withdraws `focusTimer`; for an event it sets `finished` and posts `focusFinished`; a newer event replaces one that still waits, since only the newest says what to do now. Clicking something in either alert, or a new session, withdraws the alert. It starts in `NotchActivities.start()` after registration, and calls `restore()` first.
- [ ] **Step 2: Build the timer wings.** `.sides`, width 54, or 74 from one hour up. Leading: timer icon, a cup during a break. Trailing: `shortCountdown`, left to right in both languages. Paused: dimmed. A stopwatch uses `playbackTime`, which rounds down; `shortCountdown` rounds up. The second-by-second redraw is inside the visible view only.
- [ ] **Step 3: Build the time-is-up alert.** Focus ended: "Time for a break", with "OK". Break ended: "Break is over", with "Start focus" and "OK". Timer ended: "Time is up", with the task's name if it has one, and "OK".
- [ ] **Step 4: Give the task alert its "Start focus" button.** It shows only while `tracker.canStartFocus`, starts a Pomodoro named after the task and closes the alert.
- [ ] **Step 5: Check in the harness,** with sound replaced by a counter and the time passed in: timer alone, with music, paused with and without music, one hour and more, a break, each alert closed and open, an alert behind an adhan, a task alert with a session running, paused and waiting. Render ar and en, with and without a camera. Expected: matches section 1, and the wings do not move while the digits change.
- [ ] **Step 6: Arabic check, build.** Commit "Show the running timer beside the camera".

### Task 5: The Focus page and its settings

**Files:**
- Create: `Day/FocusView.swift`, `Day/FocusWeekView.swift`
- Modify: `Day/DayPage.swift` (`case focus`, icon `timer`), `Day/DayTabView.swift`, `Day/DaySettingsView.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: `FocusController`, `WorshipServices.shared.clock`, `WorshipClock.lastDays`.

- [ ] **Step 1: Build the page** like section 7: ring with the time (a timer's ring follows `remaining`, since `elapsed` leaves sleep out) and "Focus 2 of 4", the three modes, Pause and End, "For: …", the goal bar, seven bars with today last in reading order. The modes are locked while a session runs or is paused. Timer lengths are chips, with a field for any length from 1 to 180 minutes. A waiting Pomodoro shows "Start focus". The goal bar stops at full; its text goes on, as in "2:40 of 2:00". Today's bar is relative to the longest of the seven days and the goal.
- [ ] **Step 2: Add to Settings → Today:** focus (5 to 180 minutes), break (1 to 30), long break (5 to 60), sound when time is up, daily goal (30 minutes to 12 hours, in half hours). A change of lengths counts from the next session.
- [ ] **Step 3: Check.** Render ar and en: idle in each mode, running, paused, break, waiting, over an hour, no focus yet, a full week, more than the goal, a long task name, not saving. Then the Arabic check and the build. Expected: matches sections 7 and 9; the ring is still with Reduce Motion.
- [ ] **Step 4: Commit** "Add the Focus page and its goal".

### Task 6: Freeze version 2 and check the whole part

- [ ] **Step 1: Write `Fixtures/Planner-2.0.0.store`** as in 4b's Task 2: tasks, stretches on three days, and a paused Pomodoro in round 2. Add `opensThePlannerStoreOfPhase4c`. Frozen from the first build that runs on the user's Mac, or the merge, as in 4b.
- [ ] **Step 2: Run everything:** package tests, the Arabic check, Debug and Release builds.
- [ ] **Step 3: Idle check in the harness.** With no session, and with one paused or waiting: `FocusController` has no timer. Running with the notch hidden: one wake a minute and no redraw.
- [ ] **Step 4: Ask for a measurement** with `scripts/performance/measure.py` when the coordinator runs this build, as in 4b: idle, then with a session running.
- [ ] **Step 5: Update** the README and roadmap. Tell phase 7's thread, through the coordinator, that the two ids and `FocusController.shared.tracker.session` are merged. Whole-branch review, fixes, push, PR against `main`.
- [ ] **Step 6: Add to "For the user to try":** a timer through a closed lid, the sound when time is up, a Pomodoro with music, "Start focus" from a task alert. Message the coordinator.
