# Sakina Phase 4d: Habits Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add daily habits that take one click to mark, with a week, a streak and the last 30 days.

**Architecture:** Streaks are a pure value in `SakinaKit`, computed from the marked days. `PlannerStore` gains habits and their days in schema version 3, with the same list rules as extra worship. The page draws seven cells that each carry their own day, so a click marks the day the user sees.

**Tech Stack:** Swift 6 package, SwiftUI, SwiftData, Observation, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase4-day-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase4-day.html`, sections 8 and 9

## Before starting

- 4c is merged. Work on a new branch `feature/phase4d-habits` from `origin/main`.
- Compare every name under "Consumes" with the merged code, and correct this plan in its own commit before Task 1.
- `PlannerSchemaV1`, `PlannerSchemaV2` and the committed store fixtures are frozen.

## Global Constraints

- Rules and storage go in `Packages/SakinaKit/Sources/SakinaKit/Day/`, app code in `boringNotch/Sakina/Day/`. No upstream file changes in this part.
- Habits are daily, and done or not done. No amounts, no weekdays.
- The day is Fajr to Fajr, through `WorshipClock`. With no location it changes at midnight.
- A streak is the run of marked days up to today, or up to yesterday while today is still open. Days before a habit was added are blank and never break it.
- Any of the seven cells can be marked or cleared, those before the habit was added included.
- Removing a habit hides it from today on and keeps past days.
- Streaks are for habits only, never for prayers. No red among the colors, no "missed", no alerts, no timer.
- Every new text has `en` and `ar` values in `boringNotch/Localizable.xcstrings`, copied from the mockup's `T` where it has them. Counted days use plural variations, all six forms in Arabic. Digits come from `PrayerTimeText`.
- Animations go through `NotchMotion`, so Reduce Motion is honored.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. Arabic check: `python3 scripts/localization/check_arabic.py`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. 20 GiB free first, and one build at a time on this Mac.
- Never write in `build/trial`, and never open a second Sakina with a visible window. Views are checked with the off-screen harness, which is never committed.

## Review Focus

1. **A habit is marked at 00:30.** It counts for the day that is ending, and the streak holds. Pinned in Task 1.
2. **The page is open while Fajr passes, and an old cell is clicked.** The day under the pointer is marked, not the day that took its place. Pinned in Tasks 2 and 3.
3. **A habit is removed and one with the same name is added.** Past days keep the old one, and the new one starts with no streak. Pinned in Task 2.
4. **A change of city moves the day back.** A habit added today stays visible. Pinned in Task 2.
5. **Two habits are marked quickly one after the other.** Both marks are kept, in one record for the day. Pinned in Task 2.

## Files

| File | Responsibility |
|---|---|
| `SakinaKit/Day/Habit.swift` | A habit, its color, its streaks |
| `SakinaKit/Storage/ListEntry.swift` | List rules that worship and habits share |
| `SakinaKit/Day/PlannerSchema.swift`, `PlannerStore.swift` | Schema V3, habits and their days |
| `boringNotch/Sakina/Day/HabitsView.swift`, `HabitDetailView.swift`, `HabitEditor.swift` | The page, 30 days, add and rename |

---

### Task 1: Streaks

**Files:**
- Create: `Day/Habit.swift`
- Test: `HabitTests.swift`

**Interfaces:**
- Consumes: `WorshipDay.adding`, `WorshipClock.lastDays` (both from 4c).
- Produces:
```swift
public enum HabitColor: String, CaseIterable, Codable, Sendable {
    case blue, orange, green, purple, teal, yellow, pink, indigo
}
public struct Habit: Identifiable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var color: HabitColor
}
public struct HabitHistory: Equatable, Sendable {
    public enum Cell: Equatable, Sendable { case done, notDone, beforeAdded }
    public init(marked: Set<WorshipDay>, addedOn: WorshipDay, today: WorshipDay)
    public var currentStreak: Int { get }
    public var longestStreak: Int { get }
    public func cell(on day: WorshipDay) -> Cell                 // a marked day before the start is .done
    public func doneCount(inLast days: Int) -> Int
}
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func aStreakEndsTodayOrYesterday()          // marked D-2, D-1, today open: 2; with today: 3; D-1 cleared: 0, or 1 with today
@Test func markedAtHalfPastMidnightCountsForTheEndingDay()   // clock with Fajr 05:00, day(at: 00:30): the streak goes on
@Test func withoutALocationTheDayChangesAtMidnight()
@Test func daysBeforeTheStartNeverBreakAStreak()  // added on D, marked D-3, D-1 and D, D-2 blank: 3
@Test func aBlankDayIsNotADay()                   // the same days: cell(D-2) == .beforeAdded, D-3 == .done
@Test func theLongestStreakMayBeOver()            // 19 days in the past, 12 now: 12 and 19
@Test func streaksCrossMonthsAndYears()
@Test func aDayInTheFutureDoesNotCount()          // left by a day that moved back
@Test func theLast30DaysIncludeToday()
@Test func noMarksMeanZero()
```
- [ ] **Step 2: Run them.** Expected: FAIL. **Step 3: Implement.** **Step 4: Run all package tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Count habit streaks from the marked days".

### Task 2: The third schema

**Files:**
- Create: `Storage/ListEntry.swift` (moved out of `WorshipSchema.swift` and `WorshipStore.swift`)
- Modify: `Day/PlannerSchema.swift`, `Day/PlannerStore.swift`, `Worship/WorshipSchema.swift`, `Worship/WorshipStore.swift`
- Test: `PlannerHabitTests.swift`, `StoreFixtureTests.swift`

**Interfaces:**
- Consumes: `StoreFile`, `ListEntry`, `ListRecord`.
- Produces:
```swift
extension PlannerStore {
    public func habits(on day: WorshipDay) -> [Habit]            // in the user's order, without those hidden by then
    public func addHabit(name: String, color: HabitColor, on day: WorshipDay)
    public func saveHabit(_ habit: Habit)                        // name and color
    public func moveHabit(_ id: UUID, by places: Int, on day: WorshipDay)
    public func removeHabit(_ id: UUID, from day: WorshipDay)
    public func toggleHabit(_ id: UUID, on day: WorshipDay, today: WorshipDay)   // the last seven days, and the one just before them for a click that crosses Fajr
    public func markedHabits(on day: WorshipDay) -> Set<UUID>
    public func history(of id: UUID, today: WorshipDay) -> HabitHistory?
}
```

- [ ] **Step 1: Write the failing tests:**
```swift
@Test func phase4cStoreGainsHabits()                  // Planner-2.0.0: tasks, stretches and the paused session equal; a habit saved, reopened
@Test func phase4bStoreGoesThroughBothMigrations()    // Planner-1.0.0 straight to V3, every task equal

@Test func habitsAndMarksSurviveReopening()
@Test func markingTwiceClearsTheMark()
@Test func onlyTheLastSevenDaysCanBeMarked()          // today-6 yes, today-7 too (a cell clicked across Fajr); today-8 and tomorrow no
@Test func theDayOfTheCellIsMarked()                  // cell of D clicked when today is already D+1: D changes, D+1 does not
@Test func quickMarksAreAllKept()                     // three habits on one day, one record
@Test func removingKeepsPastDays()
@Test func aNewHabitWithTheSameNameStartsAgain()
@Test func whatIsAddedStaysWhenTheDayMovesBack()
@Test func habitsKeepTheirOrder()                     // moves count only the habits shown that day
@Test func aBlankNameIsNotSaved()
@Test func anUnknownColorIsShownAsBlue()              // and the stored value stays
@Test func aFailedSaveKeepsTheMarkUntilTheNextOne()
@Test func aDayThatCannotBeReadIsNotOverwritten()
```
- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Move `ListEntry`, `ListRecord` and the array helpers** to their own file. `WorshipStoreTests` passes unedited.
- [ ] **Step 4: Implement.** `PlannerSchemaV3` is 3.0.0: the models of V2 unchanged, plus `HabitRecord` (`id` unique, `name`, `color`, `position`, `addedOn`, `hiddenFrom`) and `HabitDayRecord` (`day` unique, `habits: [String]`). `PlannerMigrations` gets a second lightweight stage. The marked days of all habits are read once, on the first `history` call, and kept up to date after that. Each `HabitHistory` is kept until the marks or the day change, because one with years of marks takes milliseconds to build.
- [ ] **Step 5: Run all package tests.** Expected: PASS.
- [ ] **Step 6: Commit** "Store habits and the days they were done".

### Task 3: The Habits page

**Files:**
- Create: `Day/HabitsView.swift`, `Day/HabitDetailView.swift`
- Modify: `Day/DayPage.swift` (`case habits`, icon `flame.fill`), `Day/DayTabView.swift`, `Day/DayNotchState.swift`, `Localizable.xcstrings`

**Interfaces:**
- Consumes: Tasks 1 and 2, `WorshipServices.shared` (`clock`, `now`, `refresh()`), `PageMessage`.
- Produces: `HabitColor.color: Color` and `HabitCircle(habit:isDone:action:)`, which 4e uses.

- [ ] **Step 1: Build the page** like section 8: weekday letters, then a row per habit with color, name, seven cells and streak. Today is last in reading order, so on the left in Arabic, and has the mockup's outline. Each cell is built from its `WorshipDay` and passes that day to `toggleHabit`, with today read after `refresh()`. Days before the habit was added are empty outlines unless they are marked: then they look done. More than four rows scroll and report `onScrollAreaHover`. VoiceOver reads the habit, the date, and done or not done.
- [ ] **Step 2: Build the detail** that a click on the name opens: back arrow, current streak, longest streak, how many of the last 30 days, and 30 cells that cannot be clicked. It closes with the notch.
- [ ] **Step 3: Without habits,** one line and "Add a habit", which opens Settings → Today.
- [ ] **Step 4: Check.** Render ar and en: none, 1, 4 and 9 habits, a long name, a habit added today, streaks of 0, 1, 2, 3, 11 and 100 days (the Arabic plural forms), 00:30 before Fajr, the detail, not saving. In the harness, let Fajr pass between drawing and clicking. Then the Arabic check and the build. Expected: matches section 8.
- [ ] **Step 5: Commit** "Add the Habits page".

### Task 4: Settings and the frozen version 3

**Files:**
- Create: `Day/HabitEditor.swift`, `Fixtures/Planner-3.0.0.store`
- Modify: `Day/DaySettingsView.swift`, `Localizable.xcstrings`, `StoreFixtureTests.swift`

- [ ] **Step 1: Build the list in Settings → Today:** color, name, edit, move up and down, remove, and "Add habit", with the same controls as My adhkar in Settings → Worship. The editor uses `EditorSheet` with a name and the eight colors. A new habit gets the first color not in use.
- [ ] **Step 2: Check.** Render ar and en: empty, 4 and 9 habits, the editor with a blank name (saving disabled).
- [ ] **Step 3: Write the fixture** as in 4b's Task 2: the content of 2.0.0 plus three habits, one hidden, and marks on ten days. Add `opensThePlannerStoreOfPhase4d`. Frozen from the first build that runs on the user's Mac, or the merge, as in 4b.
- [ ] **Step 4: Run everything:** package tests, the Arabic check, Debug and Release builds. In the harness, the Habits page adds no timer. When the coordinator runs this build, ask for an idle measurement with `scripts/performance/measure.py`.
- [ ] **Step 5: Commit** "Add, order and remove habits in Settings". Update the README and roadmap. Whole-branch review, fixes, push, PR against `main`.
- [ ] **Step 6: Add to "For the user to try":** a habit marked after midnight and again in the morning. Message the coordinator.
