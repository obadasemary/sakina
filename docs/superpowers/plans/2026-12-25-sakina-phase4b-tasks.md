# Sakina Phase 4b: Tasks Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Today tab with timed tasks, an entry window and a start alert in the closed notch, stored in a new `Planner.store`.

**Architecture:** Task times, alert rules and `PlannerStore` live in `SakinaKit`, with the date and calendar passed in. The app adds `boringNotch/Sakina/Day/`: one service that owns the store and one timer, the pages, and one notch activity posted to `NotchSlotController`. The opening, version guard and saving state of `WorshipStore` move into one piece that both stores use.

**Tech Stack:** Swift 6 package, SwiftUI, SwiftData, Observation, Defaults, KeyboardShortcuts, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase4-day-design.md`; the closed notch: `2026-12-24-sakina-notch-slot-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase4-day.html`, sections 2, 3, 6 and 9

## Before starting

- Phase 3 is merged and this branch is rebased on `585d8e3`. Names below are checked against that commit. Tasks 2, 3 and 4 are done.
- `Packages/SakinaKit` tests run with `/usr/bin/xcrun --toolchain XcodeDefault swift test --package-path Packages/SakinaKit`. "Could not build Objective-C module" means a stale module cache: use a fresh `CLANG_MODULE_CACHE_PATH` and `--scratch-path`.
- No build of this branch runs on the user's Mac before Task 8 has committed `Planner-1.0.0.store`. Harness builds never open `Planner.store` in the user's folder: they inject a store in a temporary folder.

## Global Constraints

- Rules and storage go in `Packages/SakinaKit/Sources/SakinaKit/Day/`, app code in `boringNotch/Sakina/Day/`. Files there join the target by themselves: no project file edits.
- Upstream edits in the whole part: one case in `NotchViews`, one entry in `tabs`, one case in `ContentView`'s switch, one link and one case in `SettingsView`.
- A task has a name, a date, a start and a length: more than zero and less than 24 hours.
- Tasks follow the Mac's time zone, not the prayer city's. Never pass them `WorshipServices.timeText`: it carries the city's zone.
- No red, no "missed". No network, no macOS notifications.
- The notch never takes the keyboard and never opens by itself. Only the entry window does, after a click or the shortcut.
- The alert never pauses music, and makes no sound during an adhan. Its sound is off by default.
- Colors come from `Color.prayer…`, digits and times from `PrayerTimeText`. In Arabic, no middle dot beside a digit.
- Every new text has `en` and `ar` values in `boringNotch/Localizable.xcstrings`. Texts that the mockup has are copied from its `T` object.
- Animations go through `NotchMotion`, so Reduce Motion is honored.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. Arabic check: `python3 scripts/localization/check_arabic.py`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. 20 GiB free first, and one build at a time on this Mac.
- `build/trial` holds the user's running Sakina: never write in it, and never open a second Sakina with a visible window. Views are checked with the off-screen harness in `.superpowers/sdd/2026-12-24-sakina-phase4a-notch-slot/harness`, which is never committed.
- No sound, clock change, sleep or lock during development.

## Review Focus

1. **Two tasks start together, and the second ends while the first still waits behind the adhan.** Only the first is announced; no alert for a task that is over. Pinned in Task 4.
2. **The Mac moves to another time zone.** 11:00 stays 11:00, and a task that this carries into its time is announced once. Pinned in Tasks 3 and 4.
3. **A task from 23:30 to 01:00, seen at 00:30.** It is still in the list, still glows, and shows 30 minutes left. Pinned in Task 3.
4. **The volume keys are pressed during an alert.** The alert returns and the sound is not played again. Pinned in Task 4.
5. **An older Sakina opens a newer `Planner.store`.** The file is left untouched and the page says that nothing is being saved. Pinned in Task 3.

## Files

| File | Responsibility |
|---|---|
| `SakinaKit/Storage/StoreFile.swift` | Opens a store, guards against newer versions, saves, knows whether saving works |
| `SakinaKit/Day/CivilDay.swift` | A calendar date and its arithmetic |
| `SakinaKit/Day/PlannedTask.swift`, `TaskDraft.swift` | A task's times, and what the entry window may save |
| `SakinaKit/Day/PlannerSchema.swift`, `PlannerStore.swift` | Schema V1 and the task records |
| `SakinaKit/Day/TaskAlertPlanner.swift`, `AlertSoundRule.swift` | Who is announced, when, and with sound |
| `SakinaKit/Notch/DayActivities.swift` | Ids and requests of phase 4's activities |
| `boringNotch/Sakina/Observing.swift` | The shared observe helper |
| `boringNotch/Sakina/PageRail.swift` | The side icons, for every tab that has pages |
| `boringNotch/Sakina/Day/` | `PlannerServices`, `DayPage`, `DayTabView`, `DayNotchState`, `TasksView`, `TaskEntryPanel`, `TaskEntryView`, `TaskAlertActivity`, `TaskAlertViews`, `AlertSound`, `DaySettingsView` |

---

### Task 1: One observe helper

**Files:**
- Create: `boringNotch/Sakina/Observing.swift`
- Modify: `Prayer/AdhanController.swift`, `Worship/DhikrReminder.swift`, `Worship/WorshipServices.swift`, `Location/PrayerLocationProvider.swift`, `ScreenLock.swift`, `Notch/NotchSlotController.swift`

**Interfaces:**
- Produces (phase 5 uses it too):
```swift
extension NotificationCenter {
    @MainActor func observe<Owner: AnyObject & Sendable>(
        _ name: Notification.Name, for owner: Owner,
        perform action: @escaping @Sendable @MainActor (Owner) -> Void
    )
}
extension PrayerLocationProvider {
    static func onChange<Owner: AnyObject & Sendable>(
        for owner: Owner, perform action: @escaping @Sendable @MainActor (Owner) -> Void
    )
}
```

- [ ] **Step 1: Write the helper.** Notifications arrive on the main queue and hold the owner weakly. `onChange` follows `PrayerLocationProvider.shared.revision` and observes again before it calls the action, as both copies do today.
- [ ] **Step 2: Replace every copy,** private `observe`, `updateAfter` and `observeLocation` methods included. Run `grep -rnE "addObserver\(forName|withObservationTracking" boringNotch/Sakina`. Expected: only `Observing.swift`, and `Quran/QuranAudioEngine.swift`, which watches one player item and removes its observers itself.
- [ ] **Step 3: Build, and compare the list of observed notifications before and after.** Expected: the same names, centers and actions.
- [ ] **Step 4: Commit** "Share one helper for system and location changes".

### Task 2: One way to open and save a store

**Files:**
- Create: `Storage/StoreFile.swift`, `Tests/SakinaKitTests/Fixtures/Worship-1.0.0.store`
- Modify: `Worship/WorshipStore.swift`
- Test: `StoreFixtureTests.swift` (new). `WorshipStoreTests.swift` is not edited in this task: it proves that nothing changed.

**Interfaces:**
- Produces, internal to `SakinaKit`:
```swift
@MainActor @Observable final class StoreFile {
    private(set) var isSaving: Bool
    private(set) var revision: Int
    let container: ModelContainer

    init(
        _ version: any VersionedSchema.Type, migrations: (any SchemaMigrationPlan.Type)? = nil,
        url: URL, load: (ModelContext) throws -> Void
    )
    func save(_ write: (ModelContext) throws -> Void, onSaved: () -> Void = {})   // onSaved: after the save, before isSaving and revision change
    func noteUnreadable()                       // revision + 1, isSaving unchanged
}
```

- [ ] **Step 1: Write the worship fixture with today's code,** before any change. A test `writesWorshipFixture`, enabled only when `STORE_FIXTURE_FOLDER` is set, fills every field: two days with prayers, sunnah, extras, 7 Quran pages, a tasbeeh and adhkar counts; two extras of which one is hidden; two custom adhkar in changed order, with the phrases that `WorshipStoreTests` already uses. Then `sqlite3 <file> "pragma wal_checkpoint(truncate);"` and copy only the `.store` file. Opening that single file without `-wal` and `-shm` was tried on 2026-12-25 and works.
- [ ] **Step 2: Write the fixture test.** It copies the file to a temporary folder first.
```swift
@Test func opensTheWorshipStoreOfPhase2()     // every value above; then a new mark is saved, and a third opening shows old and new
```
Run it. Expected: PASS with today's code, which shows that the fixture is right.
- [ ] **Step 3: Move opening, the newer-version guard, the temporary container, `isSaving`, `revision` and the save bracket into `StoreFile`.** `WorshipStore` keeps its public API, its caches and its unsaved sets. It passes no migration plan, as today. `load` reads the lists, and an error there means the temporary container, as today.
- [ ] **Step 4: Run all package tests.** Expected: PASS, and `git diff --stat` does not list `WorshipStoreTests.swift`.
- [ ] **Step 5: Commit** "Move store opening and saving into one shared piece".

### Task 3: Tasks and their store

**Files:**
- Create: `Day/CivilDay.swift`, `Day/PlannedTask.swift`, `Day/TaskDraft.swift`, `Day/PlannerSchema.swift`, `Day/PlannerStore.swift`
- Test: `PlannedTaskTests.swift`, `TaskDraftTests.swift`, `PlannerStoreTests.swift`

**Interfaces:**
- Consumes: `StoreFile`.
- Produces:
```swift
public struct CivilDay: Hashable, Comparable, Sendable {
    public let id: String                                        // "2027-01-15", Gregorian, Western digits
    public init(of date: Date, in calendar: Calendar)
    public func adding(_ days: Int) -> CivilDay
    public func start(in calendar: Calendar) -> Date
}
public struct PlannedTask: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var day: CivilDay
    public var startMinute: Int                                  // 0..<1440, as written on the clock
    public var minutes: Int                                      // 1..<1440
    public var isDone: Bool
    public func interval(in calendar: Calendar) -> DateInterval
    public func isRunning(at now: Date, in calendar: Calendar) -> Bool   // start included, end not, false when done
}
public struct TaskDraft: Equatable, Sendable {
    public var name: String, day: CivilDay, startMinute: Int, minutes: Int
    public init(on day: CivilDay, at now: Date, in calendar: Calendar)
    public init(_ task: PlannedTask)
    public func endMinute(in calendar: Calendar) -> Int          // on the clock of the draft's day
    public mutating func setEndMinute(_ minute: Int, in calendar: Calendar)   // the first time the clock shows it after the start
    public var isValid: Bool { get }
    public func task(replacing old: PlannedTask?) -> PlannedTask?
}
@MainActor @Observable public final class PlannerStore {
    public var isSaving: Bool { get }
    public init(url: URL)
    public func tasks(on day: CivilDay) -> [PlannedTask]         // by start, then name
    public func shownTasks(on day: CivilDay, at now: Date, in calendar: Calendar) -> [PlannedTask]
    public func tasksThatCanRun(on day: CivilDay) -> [PlannedTask]   // two days back: a 23 hour day fits inside one task
    public func save(_ task: PlannedTask)
    public func setDone(_ isDone: Bool, _ id: UUID)
    public func delete(_ id: UUID)
}
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func elevenStaysElevenInAnotherTimeZone()   // 11:00 in Cairo and in New York: hour 11 in both, day unchanged
@Test func aTaskMayEndAfterMidnight()             // 23:30 + 90 min ends 01:00 the next day
@Test func elevenStaysElevenOnClockChangeDays()   // Cairo 2027-04-30 and New York 2027-11-07: the start's hour is 11
@Test func aTaskOnAClockChangeKeepsItsLength()    // New York 2027-03-14, 02:30 for 60 min: starts 03:30, lasts 3600 s
@Test func runningIncludesTheStartAndNotTheEnd()
@Test func aDoneTaskIsNotRunning()
@Test func daysCrossMonthsAndYears()              // 2026-12-31 + 1, 2027-03-01 - 1, 2028-02-28 + 1
@Test func aNewDraftStartsAtTheNextHalfHour()     // 11:20 -> 11:30; 11:30 -> 11:30; 60 minutes
@Test func aDraftLateAtNightMovesToTomorrow()     // 23:40, on today -> tomorrow 00:00
@Test func anEarlierEndMeansTheNextDay()          // 23:00 with end 01:00 -> 120 minutes
@Test func theSameEndIsNotValid()                 // start 11:00, end 11:00 -> isValid false
@Test func aBlankNameIsNotValid()                 // "  \n" -> task(replacing:) is nil

@Test func tasksSurviveReopening()                // every field
@Test func aTaskFromLastNightStaysWhileItRuns()   // 23:30–01:00: in shownTasks of the new day at 00:30, gone at 01:00 and when done; never on other days
@Test func editingMovesATaskToItsNewDay()
@Test func deletingSurvivesReopening()
@Test func aFailedSaveKeepsTheChangeUntilTheNextOne()     // save, done and delete, each
@Test func aFileFromANewerVersionIsLeftUntouched()        // labelled one major version above the current schema, not a fixed number: same bytes after, isSaving false
@Test func changesReachWhoeverReadThem()
```
- [ ] **Step 2: Run them.** Expected: FAIL, types missing.
- [ ] **Step 3: Implement.** `PlannerSchemaV1` is version 1.0.0 with one model, `TaskRecord` (`id` unique, `name`, `day`, `startMinute`, `minutes`, `isDone`). It stores what the clock said, never a `Date`. A start is made from calendar components (day, hour, minute), never by adding minutes to the start of the day, which is an hour off when the clocks change. The store caches by day and keeps unsaved changes, as `WorshipStore` does.
- [ ] **Step 4: Run all package tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Add timed tasks and their own store".

### Task 4: Who is announced

**Files:**
- Create: `Day/TaskAlertPlanner.swift`, `Day/AlertSoundRule.swift`, `Notch/DayActivities.swift`
- Test: `TaskAlertPlannerTests.swift`, `DayActivitiesTests.swift`

**Interfaces:**
- Consumes: `PlannedTask`, `NotchRequest`, `NotchSlot`.
- Produces:
```swift
public struct TaskAlert: Equatable, Sendable {
    public let task: PlannedTask
    public let start: Date, end: Date
}
public struct TaskAlertPlanner: Sendable {
    public private(set) var current: TaskAlert?
    public init()
    public mutating func update(_ tasks: [PlannedTask], isOn: Bool, at now: Date, in calendar: Calendar)
    public mutating func noteEdit(of id: UUID, to task: PlannedTask?)   // forgets a start that the edit moved or removed
    public mutating func finishCurrent(at now: Date)              // OK or expired
    public func nextWake(after now: Date, in calendar: Calendar) -> Date   // next start today, or midnight
}
public struct AlertSoundRule<ID: Equatable & Sendable>: Sendable {
    public init()
    public mutating func shouldPlay(for id: ID, isOn: Bool, isAdhanSounding: Bool) -> Bool   // true at most once for an id
}
extension NotchActivityID { public static let taskStart: Self }      // "taskStart", which phase 7 never allows while locked
extension NotchRequest { public static func taskStart(until end: Date) -> NotchRequest }
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func announcesATaskAtItsStart()
@Test func aTaskAddedAfterItsStartIsNotAnnounced()       // saved at 11:00:30 for 11:00
@Test func movingATaskIntoThePastIsNotAnnounced()        // 12:00 edited to 10:30 at 11:00
@Test func aDoneOrDeletedTaskIsNotAnnounced()            // before its start, while queued, and while current -> current moves on
@Test func afterSleepOnlyARunningTaskIsAnnounced()       // slept 10:00–12:00: 10:30–11:30 no, 11:00–12:30 yes with start 11:00
@Test func tasksThatStartTogetherComeOneByOne()
@Test func aQueuedTaskThatEndsIsDropped()                // the second ends while the first is current
@Test func aNewTimeZoneCanStartATask()                   // same clock time now in the past and running -> announced once
@Test func movingTheClockBackDoesNotAnnounceAgain()
@Test func launchingDuringATaskIsQuiet()                 // first update at 11:10 for 11:00–12:30
@Test func turningAlertsOffClearsThem()
@Test func withNothingLeftTodayOnlyMidnightRemains()     // no tasks; only past or done ones; only tomorrow's; or alerts off
@Test func aSoundPlaysOnceForAnAlert()                   // the second call for the same id is false; off is false; adhan is false

@Test func aTaskWaitsForTheAdhanUntilItsEnd()            // in a NotchSlot: the adhan ends before the task does -> shown; after -> ended(.waitedTooLong)
@Test func aCoveredTaskAlertComesBack()                  // .hud over it, then .shown again
```
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** The planner remembers the clock time of each task it has seen before its start. A task is due when that clock time is unchanged, its start has come, its end has not, and it is not done. Request: `timely`, places wings, row and header, `.seconds(30)`, `.wait(until: end)`, `.always`, `blocksHoverOpen: true`.
- [ ] **Step 4: Run all package tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Decide which task starts are announced".

### Task 5: The Today tab and the Tasks page

**Files:**
- Create: `PageRail.swift`, `Day/PlannerServices.swift`, `Day/DayPage.swift`, `Day/DayTabView.swift`, `Day/DayNotchState.swift`, `Day/TasksView.swift`
- Modify: `Worship/WorshipTabView.swift`, `Worship/WorshipPage.swift`, `Worship/WorshipNotchState.swift`, `Settings/SakinaDefaults.swift`, `enums/generic.swift`, `TabSelectionView.swift`, `ContentView.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: Tasks 1, 3 and 4.
- Produces:
```swift
protocol RailPage: CaseIterable, Hashable where AllCases: RandomAccessCollection {
    var title: String { get }
    var icon: String { get }
}
struct PageRail<Page: RailPage>: View { @Binding var selection: Page }     // phase 5's Tools tab uses it

enum DayPage: String, RailPage, Defaults.Serializable { case tasks }        // key "dayPage"
@MainActor @Observable final class PlannerServices {
    static let shared: PlannerServices
    let store: PlannerStore
    private(set) var now: Date
    var calendar: Calendar { get }                                         // the Mac's time zone
    var timeText: PrayerTimeText { get }                                   // the Mac's time zone
    var today: CivilDay { get }
    func start()
    func refresh()
}
```

- [ ] **Step 1: Move `WorshipRail` into `PageRail`** and render the Prayer tab before and after. Expected: identical pictures.
- [ ] **Step 2: Add the tab.** `NotchViews.today`, icon `sun.max.fill`, "Today" / "اليوم", after Prayer. With one page the rail still shows its one icon.
- [ ] **Step 3: Build `PlannerServices`.** The file is `Sakina/Planner.store`; in Debug with `--now` it is `Planner-now.store`, through the same `LaunchClock`. It holds the part's only timer, set to `TaskAlertPlanner.nextWake`. It updates after a store change, wake, clock change and time zone change. The zone is reset first with `TimeZone.ReferenceType.resetSystemTimeZone()`, as `DhikrReminder` does.
- [ ] **Step 4: Build the Tasks page** like the mockup: arrows with the date, "New task", then rows of circle, time range and name. The arrows go to any day. The chosen day is kept per notch in `DayNotchState`, which `WorshipNotchState.Scope` puts in the environment beside its own state, so `ContentView` needs no second modifier. It returns to today when the notch closes. A running task has `Color.prayerCurrent` behind it, green text and "Now, … left", which redraws once a minute only while shown. A done task is dimmed. An empty day has one quiet line. `NotSavingText` shows when `store.isSaving` is false. More rows than fit scroll and report `onScrollAreaHover`.
- [ ] **Step 5: Check.** Render ar and en: no tasks, 4 tasks, 9 tasks, two overlapping, a 60-letter name, a mixed Arabic and English name, tomorrow, not saving. Then the Arabic check and the build. Expected: matches section 6, and four tabs clear the camera.
- [ ] **Step 6: Commit** "Add the Today tab with the day's tasks".

### Task 6: The entry window

**Files:**
- Create: `Day/TaskEntryPanel.swift`, `Day/TaskEntryView.swift`
- Modify: `Day/TasksView.swift`, `Day/PlannerServices.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: `TaskDraft`, `PlannerServices`.
- Produces:
```swift
@MainActor final class TaskEntryPanel: NSPanel {
    static func show(_ draft: TaskDraft, editing task: PlannedTask? = nil, on screen: NSScreen?)
}
extension KeyboardShortcuts.Name { static let newTask: Self }     // "newTask", no default, in TaskEntryPanel.swift
```

- [ ] **Step 1: Build the panel.** One at a time, centered under the notch of the screen that asked, or of the screen with the pointer for the shortcut. It is a non-activating panel that can become key, floats above normal windows and joins the current Space. It is never added to the notch's private window space, so the lock screen covers it. It is ordered out on lock and returns on unlock with the typed text; the shortcut does nothing while locked.
- [ ] **Step 2: Build the form** from the mockup's panel: name with the focus, day, start, then 30 minutes, 1 hour, 1½ hours and an end time. Return saves when `isValid`, Escape closes, and closing the notch leaves it open. Asking again while it is open brings it forward and keeps what was typed. When editing, the button says "Save" and "Delete" needs a second click on the same button.
- [ ] **Step 3: Connect** "New task" (for the day shown), a click on a name, and the shortcut (for today). Each save, and each done or delete, updates the alert planner at once.
- [ ] **Step 4: Check.** Render ar and en: new, editing, delete asked, an invalid end, a long name. In the harness, send Return and Escape to the panel without showing it. Expected: saved once, closed, nothing saved with a blank name. Then the Arabic check and the build.
- [ ] **Step 5: Commit** "Add a small window to write a task".

### Task 7: The start alert and its settings

**Files:**
- Create: `Day/TaskAlertActivity.swift`, `Day/TaskAlertViews.swift`, `Day/AlertSound.swift`, `Day/DaySettingsView.swift`
- Modify: `Notch/Activities/NotchActivities.swift`, `Day/PlannerServices.swift`, `Settings/SakinaDefaults.swift`, `Settings/SettingsNavigation.swift`, `components/Settings/SettingsView.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: Task 4, `AdhanController.shared.isAdhanSounding`.
- Produces: Defaults `taskAlert` (`true`) and `taskAlertSound` (`false`); `AlertSound.play()`, one soft system sound that 4c reuses; `SettingsNavigation.showDaySettings()`; `TimelyAlertWings`, `TimelyAlertRow` and `TimelyAlertHeader`, which take an icon, texts and buttons, so that 4c's alert has the same form.

- [ ] **Step 1: Build the activity.** Wings of 130 with the adhan's gap rule: icon and time, then "OK". Row: name, time range, and room for "Start focus", which 4c adds. When the notch is open, the header shows the icon, the name and the buttons, without the time. `shown()` asks `AlertSoundRule`, keyed by the task's id and start. `ended(.expired)` calls `finishCurrent`. `.waitedTooLong` updates the planner instead: a task that is over is dropped, and one made longer meanwhile is posted again. `.skipped` does nothing.
- [ ] **Step 2: Register it and start `PlannerServices` in `NotchActivities.start()`,** content first. This also runs on the first launch, where `PrayerServices.start()` does not.
- [ ] **Step 3: Build Settings → Today** after Quran: the alert, its sound (disabled when the alert is off), and the shortcut recorder.
- [ ] **Step 4: Check in the harness,** with sound replaced by a counter: an alert closed, opened, closed again (30 seconds run once), under the volume bar (one sound), behind an adhan and after it, two together, marked done while showing, alerts turned off while showing. Render ar and en, with and without a camera, with a long name. Expected: matches section 2A.
- [ ] **Step 5: Arabic check, package tests, build.** Commit "Announce the start of a task in the notch".

### Task 8: Freeze version 1 and check the whole part

- [ ] **Step 1: Write `Fixtures/Planner-1.0.0.store`** the same way as in Task 2: five tasks over three days, one done, one past midnight, one with an Arabic name. Add `opensThePlannerStoreOfPhase4b` to `StoreFixtureTests`. From the first build that runs on the user's Mac, or the merge if that is earlier, this file and `PlannerSchemaV1` are never changed: a later change is a new version.
- [ ] **Step 2: Run everything:** package tests, the Arabic check, Debug and Release builds.
- [ ] **Step 3: Idle check in the harness.** With no task left today: one timer, set to midnight, and no redraw with the notch closed.
- [ ] **Step 4: Ask for a measurement.** When the coordinator runs this build on the user's Mac, `scripts/performance/measure.py` in its idle state stays within its limits. It only reads the running app; never start one for it.
- [ ] **Step 5: Update** the README's feature list and the roadmap. Whole-branch review, fixes, then push and open the PR against `main`.
- [ ] **Step 6: Add to "For the user to try"** in `autonomy.md`: typing in the entry window over another app, the shortcut, an alert with its sound on, an alert after real sleep, two displays. Then message the coordinator.
