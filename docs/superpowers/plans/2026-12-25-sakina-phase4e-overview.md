# Sakina Phase 4e: Overview and History Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show the whole day on one page, and let the back arrow show the days before it.

**Architecture:** `DayOverview` and `DayHistory` in `SakinaKit` gather a day from `WorshipStore` and `PlannerStore` and choose which task and prayer to show. They only read. The app draws two pages in the Today tab from them, and stores nothing new.

**Tech Stack:** Swift 6 package, SwiftUI, Observation, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase4-day-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase4-day.html`, sections 4 and 5

## Before starting

- 4d is merged. Work on a new branch `feature/phase4e-overview` from `origin/main`.
- Compare every name under "Consumes" with the merged code, and correct this plan in its own commit before Task 1.

## Global Constraints

- Rules go in `Packages/SakinaKit/Sources/SakinaKit/Day/`, app code in `boringNotch/Sakina/Day/`. No upstream file changes, no new schema version, no new setting.
- The page is of the Fajr-to-Fajr day, through `WorshipClock`. Between midnight and Fajr it stays on the ending day, while the task card follows the Mac's clock.
- History is read-only and neutral: no "missed", no red, no percentage, streak or score for prayers. Tasks done and not done look alike apart from the check mark.
- A missing piece (no city, nothing playing, no habits, no task) is one quiet line, never an empty card.
- The Hijri date uses `HijriDate` with the user's `hijriDayOffset`, as the Prayer tab does.
- The countdown redraws once a second and the clock once a minute, both only while visible.
- Every new text has `en` and `ar` values in `boringNotch/Localizable.xcstrings`, copied from the mockup's `T` where it has them. Digits and times come from `PrayerTimeText`. In Arabic, no middle dot beside a digit.
- Animations go through `NotchMotion`, so Reduce Motion is honored.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. Arabic check: `python3 scripts/localization/check_arabic.py`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. 20 GiB free first, and one build at a time on this Mac.
- Never write in `build/trial`, and never open a second Sakina with a visible window. Views are checked with the off-screen harness, which is never committed.

## Review Focus

1. **The notch is opened at 00:30.** Date, habits and focus are of the ending day; the task card shows the task that is running now. Pinned in Task 1.
2. **History at the edges.** The arrow stops at the first record, a day with nothing recorded is one line, and future tasks do not extend it. Pinned in Task 1.
3. **An extra worship or habit was removed since.** It still has its name on the days it was marked. Pinned in Task 1.
4. **Fajr passes while an old day is open.** That day stays on screen; "Today" leads to the new one. Pinned in Task 3.
5. **One of the two store files cannot be read.** The other's part of the day still shows, and the page says that marks are not being saved. Pinned in Task 1.

## Files

| File | Responsibility |
|---|---|
| `SakinaKit/Day/DayOverview.swift` | The task and prayer to show now |
| `SakinaKit/Day/DayHistory.swift` | What was recorded on a day, and the first day |
| `boringNotch/Sakina/Day/OverviewView.swift` | The cards |
| `boringNotch/Sakina/Day/OverviewClock.swift` | Date, Hijri date and clock; phase 6 puts its `ClockCard` here |
| `boringNotch/Sakina/Day/HistoryView.swift` | A past day |

---

### Task 1: One day from both stores

**Files:**
- Create: `Day/DayOverview.swift`, `Day/DayHistory.swift`
- Modify: `Worship/WorshipStore.swift`, `Day/PlannerStore.swift` (each gains `firstDay`)
- Test: `DayOverviewTests.swift`, `DayHistoryTests.swift`

**Interfaces:**
- Consumes: `PlannerStore.shownTasks`, `tasks(on:)`, `habits(on:)`, `markedHabits(on:)`, `focusSeconds(on:)`; `WorshipStore.summary(of:)`, and a new `extra(_ id:)` that finds an extra worship by id whether or not the day still lists it; `PrayerScheduler.next(after:)`.
- Produces:
```swift
extension WorshipStore { public var firstDay: WorshipDay? { get } }
extension PlannerStore { public var firstDay: WorshipDay? { get } }

public enum TaskCard: Equatable, Sendable {
    case running(PlannedTask, remaining: TimeInterval, progress: Double)
    case next(PlannedTask, start: Date)
    case nothingLeft
}
extension TaskCard {
    public init(_ tasks: [PlannedTask], at now: Date, in calendar: Calendar)
}
public struct DayHistory: Equatable, Sendable {
    public let day: WorshipDay
    public let prayers: [SakinaPrayer]                // in the order of the day
    public let sunnah: [SunnahPrayer]
    public let extras: [ExtraWorship]
    public let quranPages: Int
    public let tasbeeh: Int                           // the day's total
    public let tasks: [PlannedTask]
    public let focusSeconds: Int
    public let habits: [Habit]
    public let doneHabits: Set<UUID>
    public var isEmpty: Bool { get }
    @MainActor public init(_ day: WorshipDay, worship: WorshipStore, planner: PlannerStore)
    @MainActor public static func firstDay(worship: WorshipStore, planner: PlannerStore, today: WorshipDay) -> WorshipDay
}
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func aRunningTaskComesBeforeTheNext()
@Test func ofTwoRunningTasksTheOneEndingFirstShows()
@Test func aDoneTaskGivesWayToTheNext()
@Test func afterTheLastTaskNothingIsLeft()              // tomorrow's tasks do not show
@Test func atHalfPastMidnightTheTaskIsTheRunningOne()   // 23:30–01:00 yesterday: running, 30 min left; the page's day is still the ending one

@Test func aDayGathersBothStores()                      // every field
@Test func removedItemsKeepTheirNamesOnOldDays()        // extra worship and habit, removed later and on the same day
@Test func historyBeginsWithTheFirstRecord()            // the earlier of the two stores
@Test func futureTasksDoNotExtendHistory()              // only a task next week: firstDay == today
@Test func aNewUserHasNoEarlierDay()                    // firstDay == today
@Test func aDayWithNothingIsEmpty()                     // habits that exist but were not marked do not count
@Test func clearedMarksDoNotExtendHistory()             // a mark set and cleared leaves a record without marks: firstDay == today
@Test func aHabitShowsFromTheDayItWasAdded()            // on earlier days only if it is marked there
@Test func readingADayWritesNothing()                   // both files have the same bytes after
@Test func oneBrokenStoreLeavesTheOther()               // each way round
```
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.** A `WorshipDay` and the `CivilDay` with the same id are the same date for a past day's tasks. `firstDay` is the first day with something on it: records left empty by a cleared mark are skipped, and changes that are not saved yet count. `DayHistory.habits` are those added by that day and not hidden by then, and every habit marked on it, with its name, also when it was hidden later or on the same day; `doneHabits` holds only ids that are in `habits`.
- [ ] **Step 4: Run all package tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Gather a day from worship and planner".

### Task 2: The overview

**Files:**
- Create: `Day/OverviewView.swift`, `Day/OverviewClock.swift`
- Modify: `Day/DayPage.swift` (`case overview` first, icon `square.grid.2x2.fill`), `Day/DayTabView.swift`, `Settings/SakinaDefaults.swift` (`dayPage` is stored under the new key "todayPage" and starts as `.overview`, so that whoever used 4b to 4d also lands on it once), `Localizable.xcstrings`

**Interfaces:**
- Consumes: Task 1, `WorshipServices`, `PlannerServices`, `FocusController.shared.tracker`, `MusicManager.shared`, `HabitCircle`.
- Produces: `OverviewClock(day:now:)`, with the back arrow, which Task 3 reuses.

- [ ] **Step 1: Build the page** like section 4. Top: arrow, date, Hijri date, clock. Then the task and the next prayer with its countdown; then habits, focus against the goal, and what is playing. The next prayer comes from the scheduler of `WorshipServices`, in the city's time zone. Up to six habit circles, then "+3", which opens the Habits page.
- [ ] **Step 2: Connect the cards.** Task, habits and focus open their pages. The prayer card sets `worshipPage` to `.times` and opens the Prayer tab. The playing card opens Home. A click on a circle marks the habit for the day shown and does not open the page. Phase 3's radio and surahs appear through `MusicManager`, with no code of their own here.
- [ ] **Step 3: Write the quiet lines:** no city (a click opens the Prayer settings), no task left, no habits (a click opens Settings → Today), nothing playing.
- [ ] **Step 4: Check.** Render ar and en: everything filled, everything empty, no city, 00:30 before Fajr, 9 habits, long task and song names, more focus than the goal, not saving. Then the Arabic check and the build. Expected: matches section 4 at 640 × 190 with nothing cut.
- [ ] **Step 5: Commit** "Show the whole day on one page".

### Task 3: History

**Files:**
- Create: `Day/HistoryView.swift`
- Modify: `Day/DayNotchState.swift`, `Day/OverviewView.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: `DayHistory`, `OverviewClock`.

- [ ] **Step 1: Build the page** like section 5: date and Hijri date of that day, arrows, "Today". Cards for worship, tasks, and focus with habits. Prayers, sunnah, extra worship, pages and tasbeeh are listed only when marked. A card with more than fits scrolls. The Hijri date of a past day is that of its daytime, noon in the city's zone. The arrow is dimmed at `firstDay`.
- [ ] **Step 2: Keep the shown day in `DayNotchState`** as a date, not as a distance from today. It returns to today when the notch closes, and stays on its day when Fajr passes.
- [ ] **Step 3: Check.** Render ar and en: a full day, only worship, only tasks, an empty day, the first day, 12 tasks, removed items. In the harness: walk back to the first day and return; let Fajr pass on an old day; no click changes a mark. Then the Arabic check and the build. Expected: matches section 5.
- [ ] **Step 4: Commit** "Look back at earlier days".

### Task 4: The whole of phase 4

- [ ] **Step 1: Run everything:** package tests, the Arabic check, Debug and Release builds.
- [ ] **Step 2: Go through the design's "Done when" list,** one line of evidence for each: every page in ar and en against the mockup; a task alert during an adhan, and the song after both; the habit at 00:30; marks and focus after a new launch, a crash and each old fixture.
- [ ] **Step 3: Idle check in the harness.** With no task left today, no session and the reminder off, phase 4 has one timer, for the next change of day, and nothing redraws with the notch closed. When the coordinator runs this build, `scripts/performance/measure.py` stays within its idle and open limits.
- [ ] **Step 4: Update** the README and mark phase 4 done in the roadmap. Whole-branch review, fixes, push, PR against `main`.
- [ ] **Step 5: Add to "For the user to try":** a day used from morning to night, then the same day in history. Message the coordinator.
