# Sakina Phase 6: The Look Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give Sakina its own look: four island styles, 11 clocks and a lantern companion that follow the sky of the day.

**Architecture:** Colours, sky, clock geometry, wording and companion state are pure code in `SakinaKit`, covered by `swift test`. The app side is thin SwiftUI in `boringNotch/Sakina/Look/`. Views read one `LookPalette` from the environment; its default is Night, so anything drawn in the closed notch stays as it is.

**Tech Stack:** Swift 6, SwiftUI, AppKit, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase6-look-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase6-look.html`
**Status:** approved by the user on 2026-12-24. Code waits for the coordinator, after 4a, 3, 4b to 4e and 5.

## Global Constraints

- Start only when the coordinator gives the turn, after rebasing the unpushed branch on `origin/main`. Phases 3–5 land first and change Home, tabs and the closed notch: re-read `ContentView.swift`, `NotchHomeView.swift` and `TabSelectionView.swift`, and correct this plan's file list before Task 1.
- The companion goes through phase 4's `NotchSlotController`. No other code decides what the closed notch shows.
- The closed notch and the camera cutout are always black. Album art and the camera are never recoloured.
- Text contrast is at least 4.5:1 in every style at every minute, with Glass over white and over black.
- Defaults: Night, horizon line on, Horizon clock on, sky colour, Plain font, Lantern, gold light, sway, always.
- With no location: gold accent, no horizon line, and Horizon, Astrolabe and Until prayer show "Choose your city".
- Clocks have no seconds, update once a minute, and only while the notch is open.
- All artwork is drawn in code. No SF Symbol, image or Lottie file for a clock or the companion.
- No religious text is added. The dhikr comes from phase 2's reminder.
- YouTube is postponed (see the spec). Nothing for it is built, and section 4 of the mockup is skipped.
- Digits and hour format come from `PrayerTimeText`; the date from `HijriDate` with `Defaults[.hijriDayOffset]`; the current time from `WorshipServices.currentDate`, so `--now` works.
- Every new string has `en` and `ar` in `boringNotch/Localizable.xcstrings`, in formal Arabic as the rest of the app; the mockup's captions are explanations, not copy.
- Files in `boringNotch/Sakina` join the target by themselves: no project file edits for them.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. Follow the shared build rules in `.superpowers/coordination.md` (20 GiB free, one build at a time).
- "Render" means drawing the real view off screen at its real size in Arabic and English and comparing it with the mockup at the same time of day. The rendering code is never committed. Glass does not render off screen: its parts were checked in Task 2, and the real notch is on the trial list.
- Never show a second Sakina window or touch the user's running app. A check that needs the real notch goes on the user's trial list in Task 9.

## Review Focus

1. **Far north, or odd offsets.** Isha falls after midnight, two times cross, or one is missing. Colours and clocks never crash or run backwards; with unusable times they act as if there is no location. Pinned in Task 1.
2. **The prayer city is in another time zone.** Someone in London keeps Cairo as their city. The clock shows the Mac's own time, and prayer times stay in the city's time. Pinned in Task 5.
3. **The Mac sleeps through a change.** It closes at Asr and opens after Isha. Colours, clock and companion are right at once, not a minute later and not one mood behind. Pinned in Tasks 3 and 8.
4. **The notch is open at Fajr, or the city changes.** The horizon starts again and the colours move without reopening. Pinned in Tasks 1 and 3.
5. **Arabic with Western digits.** Algeria and Morocco write 3:11, and some regions use 24 hours. Every clock follows that, Square Kufic included. Pinned in Tasks 4 and 5.

### Task 1: Sky, palette and horizon

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Look/{RGB,SkyDay,LookPalette}.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/{SkyDayTests,LookPaletteTests}.swift`

**Interfaces:**
- Consumes: `WorshipClock.times(at:)`, `PrayerScheduler.times(onDayOf:addingDays:)`.
- Produces:
```swift
public struct RGB: Equatable, Sendable {
    public let red, green, blue: Double                       // 0...1
    public init(hex: UInt32)
    public func mixed(with other: RGB, _ amount: Double) -> RGB
    public func contrast(with other: RGB) -> Double           // WCAG
}
public struct SkyColors: Equatable, Sendable { public let top, bottom, accent: RGB }
public struct SkyDay: Equatable, Sendable {                   // one Fajr to the next
    public let times: [SakinaPrayer: Date]
    public let nextFajr, nextSunrise, previousMaghrib: Date
    public init?(times: DayPrayerTimes, next: DayPrayerTimes, previous: DayPrayerTimes)
    // nil unless previous Maghrib, all six, next Fajr and next sunrise exist and strictly ascend
    public func colors(at now: Date) -> SkyColors
    public func horizon(at now: Date) -> Double               // 0 at Fajr, 1 from Isha
    public func position(of prayer: SakinaPrayer) -> Double   // on the same line
}
public enum IslandStyle: String, CaseIterable, Codable, Sendable { case night, morning, glass, sky }
public enum LookColor: String, CaseIterable, Codable, Sendable { case sky, gold, sea, rose, sand }
public struct LookPalette: Equatable, Sendable {
    public let ink, secondary, accent: RGB
    public let background: [RGB]                              // one, or top and bottom for Sky
    public let backgroundOpacity: Double                      // 0.8 for Glass, else 1
    public let card, line, control: Layer                     // Layer { color: RGB; opacity: Double }
    public let isLight: Bool                                  // Morning only
    public init(style: IslandStyle, color: LookColor, sky: SkyColors?)
    public static let night: LookPalette                      // gold accent
}
```
- `WorshipClock.skyDay(at now: Date) -> SkyDay?`

**Values.** Sky keys (top, bottom, accent), mixed linearly in between:

| Moment | Top | Bottom | Accent |
|---|---|---|---|
| Fajr | 0D1638 | 3A3A6E | A9B6F5 |
| Sunrise | 1F2F5C | 8A5560 | F2B48C |
| 43% from sunrise to Dhuhr | 143A63 | 2E6A8E | F0CE85 |
| Dhuhr | 0F4470 | 2A6F97 | 8FD0F0 |
| Asr | 26426A | 8A6237 | F2C169 |
| Maghrib | 2A2452 | 9A4A3F | F59A78 |
| Isha | 0D1130 | 2A2458 | BBAEF5 |
| Halfway from Isha to the next Fajr | 070B1C | 141B3D | AEB4F0 |

| Style | Background | Ink | Secondary | Card | Line | Control |
|---|---|---|---|---|---|---|
| Night | 000000 | F5F5F7 | A0A0A6 | 161618 | white 16% | 2C2C2E |
| Morning | F6F0E4 | 1D2433 | 646A78 | FFFCF5 | 1D2433 17% | E6DCC8 |
| Glass | 181F2C at 80% | FFFFFF | E2E6ED | black 22% | white 26% | white 20% |
| Sky | sky top to bottom | FFFFFF | DCDFEA | black 30% | white 26% | white 20% |

Colours: gold E8C36A, sea 7FD0C4, rose F0A0A8, sand D9C4A0. In Morning any accent is mixed 60% with 3A1F2E. With `sky == nil`, the accent is gold and the Sky style uses the halfway-to-Fajr background.

- [ ] **Step 1: Write the failing tests:**

```swift
@Test func keyMomentsHaveTheirExactColors()          // Cairo, 24 December 2026, each of the 8 rows
@Test func colorsNeverJumpBetweenTwoMinutes()        // every channel moves < 0.05 a minute, Fajr to next Fajr
@Test func horizonStartsAtFajrAndRestsAfterIsha()    // 0, 0.5 halfway, 1 at Isha, 1 at 00:30, 0 at the next Fajr
@Test func ishaAfterMidnightStillWorks()             // isha at 00:40, all six ascending
@Test func missingOrCrossedTimesGiveNoSkyDay()       // asr missing; asr offset past maghrib; next day empty
@Test(arguments: IslandStyle.allCases, LookColor.allCases)
func textIsReadableAllDay(style: IslandStyle, color: LookColor)
// each minute: ink, secondary on background and card >= 4.5; accent on card >= 4.5
// Sky background sampled at 30% and 85% of its height; Glass over white and over black
@Test func morningIsTheOnlyLightStyle()
```
- [ ] **Step 2: Run, expect FAIL** ("cannot find 'SkyDay' in scope").
- [ ] **Step 3: Implement.** If a combination fails the contrast test, move only that colour toward white (dark styles) or 3A1F2E (Morning) until it passes, and list the change in the commit body.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** "Add the sky colours and island palettes".

### Task 2: Spike: glass in the notch (done 2026-12-25)

Glass stays. A separate trial app, never merged, ran the notch shape, sizes, springs, `compositingGroup` and shadow over white, black and moving stripes on macOS 26.7, with six arrangements of `NSVisualEffectView`, `NSGlassEffectView` and SwiftUI's `glassEffect`.

- [x] **Result:** open and still, all six blur the desktop and clip cleanly. With the 80% tint, secondary text measured 9.5:1 or better on all three backdrops. The corners stayed round and nothing flashed in the recorded opening and closing frames.
- [x] **Choice:** `NSVisualEffectView` with `.behindWindow`, `.hudWindow`, `.active` and dark aqua, on every macOS version. It goes inside the existing background, under the 181F2C tint, clipped by the existing `clipShape`: no `maskImage`, no availability check, no change to `ContentView`'s structure. Its blur is softer than `NSGlassEffectView`'s, so text behind it distracts less, and all versions look alike.
- **Fallback:** if it misbehaves in the real notch window, use `NSGlassEffectView` in the same place on macOS 26 and keep this one on 14 and 15.
- **Not proven, so check in Task 9:** the blur of `NSVisualEffectView` while the notch is moving (the recording method drew it flat), the real notch window with its own level and space, a Retina display, and macOS 14 and 15.

### Task 3: Island styles in the app

**Files:**
- Create: `boringNotch/Sakina/Look/{LookState,IslandBackground,HorizonLine,LookEnvironment}.swift`
- Modify: `boringNotch/ContentView.swift`, `boringNotch/Sakina/Settings/SakinaDefaults.swift`, `boringNotch/Sakina/Prayer/PrayerTabView.swift` (the `Color.prayer…` values), and the colours in `components/Notch/{BoringHeader,NotchHomeView,BoringExtrasMenu}.swift`, `components/Tabs/TabSelectionView.swift`, `components/Calendar/BoringCalendar.swift`, `components/Shelf/Views/{ShelfView,ShelfItemView,FileShareView}.swift`, `components/{HoverButton,EmptyState}.swift`, `components/Live activities/{OpenNotchHUD,BoringBattery}.swift`, `components/Webcam/WebcamView.swift`, `Sakina/Worship/*.swift`, and the open-notch pages phases 3–5 added

**Interfaces:**
- Consumes: Task 1; `NSVisualEffectView` set up as in Task 2.
- Produces:
```swift
@MainActor @Observable final class LookState {
    static let shared: LookState
    private(set) var skyDay: SkyDay?
    private(set) var palette: LookPalette
    init(services: WorshipServices, reducesTransparency: @escaping () -> Bool)
}
extension EnvironmentValues { var look: LookPalette }          // default .night
extension Color { init(_ rgb: RGB) }
struct IslandBackground: View { let isOpen: Bool }             // black while closed
struct HorizonLine: View { let day: SkyDay; let now: Date }
```
- Defaults keys: `islandStyle`, `showsHorizon`, `lookColor`.

- [ ] **Step 1: Build `LookState`.** It updates each minute only while a notch is open, and at once when the notch opens, the Mac wakes, or when style, colour, location, clock or Reduce Transparency changes. Reduce Transparency makes the Glass background fully opaque.
- [ ] **Step 2: Wire `ContentView`.** `.background(.black)` becomes `IslandBackground`. While open, set `\.look` to the current palette and the colour scheme to light for Morning; while closed, both stay Night and dark. Background and content change in the existing open animation.
- [ ] **Step 3: Replace fixed colours** in the listed files: white text → `look.ink`, grey → `look.secondary`, `prayerCard` → `look.card`, `prayerControl` and the tab capsule → `look.control`, `prayerGold` → `look.accent`. Keep white over album art, camera and thumbnails, black for the cutout, and green for a done mark; the current-prayer card becomes green at 18% so it works on paper. Delete `Color.prayer…` values that nothing uses.
- [ ] **Step 4: Add `HorizonLine`** 4 pt above the bottom edge, inset 26, on every open page: a 2 pt line, 6 pt dots, a 9 pt marker, right to left in Arabic. It takes no clicks and is one accessibility element: "Next prayer: Maghrib, 5:01 PM".
- [ ] **Step 5: Build and render** all four styles × ar and en for Home, Calendar, Shelf (empty and full), each Prayer page and the phase 3–5 pages. Expected: section 1 of the mockup, no white-on-paper text, album art unchanged, and Night identical to a render made before this task except for the horizon line.
- [ ] **Step 6: Commit** "Add the four island styles and the horizon line".

### Task 4: Clock rules

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Look/{ClockStyle,ClockGeometry,TimeLeftText,SquareKufic}.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/{ClockGeometryTests,TimeLeftTextTests,SquareKuficTests}.swift`

**Interfaces:**
- Produces:
```swift
public enum ClockStyle: String, CaseIterable, Codable, Sendable {
    case horizon, digits, crescent, astrolabe, star, beads, mashrabiya, kufic, water, makkah, untilPrayer
    public var needsPrayerTimes: Bool                          // horizon, astrolabe, untilPrayer
}
public enum ClockFont: String, CaseIterable, Codable, Sendable { case plain, rounded, plex }
public enum ClockGeometry {
    public static func hands(hour: Int, minute: Int) -> (hour: Double, minute: Double)   // degrees from 12, clockwise
    public static func dayAngle(hour: Int, minute: Int) -> Double                        // noon on top, midnight at 180
    public static func sun(at now: Date, in day: SkyDay) -> (isDay: Bool, progress: Double)
    public static func moonPhase(hijriDay: Int) -> Double                                // (day - 1) / 29.53
    public static func beads(hour: Int, minute: Int) -> (done: Int, current: Double)     // 15:11 → 2 done, 11/60
}
public struct TimeLeftText { public init(text: PrayerTimeText); public func lines(minutes: Int) -> [String] }
public enum SquareKufic { public static func rows(for character: Character) -> [[Bool]]? }   // 7 × 5
```

- [ ] **Step 1: Write the failing tests:**

```swift
@Test func handsAtQuarterToThree()                // 14:45 → 82.5 and 270
@Test func noonIsOnTopOfTheAstrolabe()            // 12:00 → 0, 18:00 → 90, 00:00 → 180
@Test func sunRunsFromSunriseToMaghrib()          // sunrise → (true, 0); one minute after Maghrib → night, near 0
@Test func moonRunsFromMaghribToTheNextSunrise()  // continues past midnight and past the next Fajr
@Test func beadsAtMidnightAndNoon()               // 00:00 and 12:00 → 11 done, 0
@Test func moonPhases()                           // day 1 → 0, day 15 → 0.474, day 30 < 1
@Test func arabicTimeLeft()
// 1 "دقيقة" · 2 "دقيقتان" · 5 "٥ دقائق" · 11 "١١ دقيقة" · 60 "ساعة" · 120 "ساعتان"
// 65 ["ساعة", "و٥ دقائق"] · 200 ["٣ ساعات", "و٢٠ دقيقة"] · 660 "١١ ساعة"
@Test func englishTimeLeft()                      // 1 "1 min" · 60 "1 hour" · 65 ["1 hour", "5 min"] · 120 "2 hours"
@Test func lastMinuteNeverReadsZero()             // 0 → "Less than a minute" / "أقل من دقيقة"
@Test func algerianArabicUsesWesternDigits()      // "ar", region DZ: 65 ["ساعة", "و5 دقائق"]
@Test func everyDigitHasAKuficShape()             // 0–9 and ٠–٩ are 7 × 5; all ten differ in each set
```
- [ ] **Step 2: Run, expect FAIL.**
- [ ] **Step 3: Implement.** Kufic shapes are the `K` tables in the mockup's script. After midnight and before sunrise, `sun` uses the ending day's Maghrib and the coming sunrise (`SkyDay.nextSunrise`). After the next Fajr, `skyDay` belongs to the new day, so `sun` takes night progress from `previousMaghrib`.
- [ ] **Step 4: Run, expect PASS.**
- [ ] **Step 5: Commit** "Add the clock rules and square Kufic digits".

### Task 5: The clock card and the first six clocks

**Files:**
- Create: `boringNotch/Sakina/Look/Clocks/{ClockCard,ClockContext,DigitsClock,HorizonClock,CrescentClock,MakkahClock,UntilPrayerClock,KuficClock}.swift`
- Modify: `SakinaDefaults.swift` (`clockStyle`, `showsClock`, `clockFont`), `Localizable.xcstrings`

**Interfaces:**
- Consumes: Tasks 1, 3 and 4.
- Produces:
```swift
struct ClockCard: View {                          // 215 × 118, corner 14, filled with look.card
    init(style: ClockStyle, font: ClockFont, services: WorshipServices = .shared)
}
struct ClockContext {                             // built once a minute, passed to every clock
    let now: Date; let time: String; let hour: String; let minute: String; let period: String?
    let hourValue: Int; let minuteValue: Int
    let weekday: String; let gregorian: String
    let hijri: String; let hijriDay: Int; let hijriDayText: String; let hijriMonthYear: String
    let city: String?; let makkahTime: String
    let day: SkyDay?; let next: PrayerEvent?; let nextTitle: String?; let isRTL: Bool
}
```

- [ ] **Step 1: Build `ClockCard`** with `TimelineView(.everyMinute)`. `time` is the Mac's time zone; prayer times and the Hijri date use the prayer city's. A 24-hour region has `period == nil` and the clocks leave no gap. For a clock that needs prayer times with `day == nil`, show `PageMessage` with "Choose your city". Horizon and Until prayer show the Hijri date for 4 s when clicked. VoiceOver reads one element: time, weekday, Hijri date.
- [ ] **Step 2: Build the six clocks.** Positions and sizes are the numbers in the mockup's `C.digits`, `C.horizon`, `C.crescent`, `C.makkah`, `C.until` and `C.kufic`, drawn in a 215 × 118 box. Makkah uses `Asia/Riyadh`; its second row is the Mac's time, labelled with the city, or "Here" / "هنا" when the city is in another time zone. Square Kufic draws the digits `PrayerTimeText` returns. Plex uses `Font.dhikr`'s font. Text shrinks to 70% before it truncates.
- [ ] **Step 3: Build and render** each clock, ar and en, at 05:20, 12:00, 15:11, 17:05 and 00:30; also 24-hour format, Arabic in Algeria, a Mac on London time with Cairo as the city, no location, all three fonts, and Hijri days 1, 8, 15, 22 and 29 for Crescent. Expected: section 2 of the mockup, nothing clipped at 22:58 or "٢٩ جمادى الآخرة ١٤٤٨".
- [ ] **Step 4: Commit** "Add the clock card and six clocks".

### Task 6: The five drawn clocks

**Files:**
- Create: `boringNotch/Sakina/Look/Clocks/{AstrolabeClock,StarClock,BeadsClock,MashrabiyaClock,WaterClock}.swift`, `boringNotch/Sakina/Look/KhatamShape.swift`

**Interfaces:**
- Consumes: `ClockContext`. Produces: `KhatamShape: Shape`, two squares 45° apart, used again in Task 8.

- [ ] **Step 1: Build them** from `C.astrolabe`, `C.star`, `C.beads`, `C.lattice` and `C.water` in the mockup. Hands and the astrolabe turn clockwise in both languages; beads and lattice cells fill from the reading side. The astrolabe's five arcs come from `SkyDay.times`. Water is `minute / 60` high and does not animate.
- [ ] **Step 2: Build and render** as in Task 5, plus minutes 0, 1, 59 and hours 12 and 1. Expected: the mockup; 0 cells at :00 and 59 at :59.
- [ ] **Step 3: Commit** "Add the astrolabe, star, beads, lattice and water clocks".

### Task 7: The clock on Home

**Files:**
- Modify: `boringNotch/components/Notch/NotchHomeView.swift`, `SakinaDefaults.swift` (`homeColumn: HomeColumn`, `.clock` or `.calendar`), `Localizable.xcstrings`
- Create: `boringNotch/Sakina/Look/HomeColumnView.swift`

- [ ] **Step 1: Build `HomeColumnView`,** 215 wide, in the calendar's place. Clock only, calendar only, or both with a small switch button that saves the choice. Neither: no column. With the camera open the clock hides and the calendar keeps its 170 pt.
- [ ] **Step 2: Keep the calendar for people who use it.** On the first launch of this version, `homeColumn` is `.calendar` if `showCalendar` is on, else `.clock`; saved once and never recomputed.
- [ ] **Step 3: If phase 4's Today view exists,** put `ClockCard` in the place its spec leaves for it.
- [ ] **Step 4: Build and render** Home ar and en: each of the four cases, camera open, and a long song title. Expected: section 1 of the mockup; the player's controls stay usable at the narrower width.
- [ ] **Step 5: Commit** "Show the clock on Home".

### Task 8: The companion

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Look/CompanionMood.swift`, `boringNotch/Sakina/Look/Companion/{Companion,CompanionView,LanternShape,CompanionShapes}.swift`
- Modify: `SakinaDefaults.swift` (`companionShape`, `companionLight`, `companionMotion`, `companionPresence`), `PrayerConfiguration.swift` (`PrayerServices.start()`), `SettingsView.swift` and `ContentView.swift` or phase 4's face content (remove the "not human face" option and its drawing)
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/CompanionMoodTests.swift`

**Interfaces:**
- Consumes: `NotchSlotController.post`, `withdraw`, `register`; `DhikrReminder.shared.current`.
- Produces:
```swift
public enum CompanionMood: Equatable, Sendable { case resting, beforePrayer, withDhikr, asleep }
public enum CompanionPresence: String, CaseIterable, Codable, Sendable { case always, whenNeeded, never }
public struct CompanionPlan: Sendable {
    public init(day: SkyDay?, presence: CompanionPresence)
    public func mood(at now: Date, isDhikrShowing: Bool) -> CompanionMood?   // nil means withdraw
    public func nextChange(after now: Date) -> Date?                         // nil when never or no day
}
enum CompanionShape: String, CaseIterable { case lantern, crescent, star, palm }
enum CompanionMotion: String, CaseIterable { case sway, breathe, still }
```

- [ ] **Step 1: Write the failing tests:**

```swift
@Test func brightensTenMinutesBeforeEachPrayer()   // 16:51 → beforePrayer, 17:01 → resting; not before sunrise
@Test func sleepsTwoHoursAfterIshaUntilFajr()      // but beforePrayer in the last ten minutes before Fajr
@Test func dhikrWinsOverOtherMoods()               // also over asleep
@Test func whenNeededAppearsOnlyThen()             // resting and asleep → nil
@Test func neverIsAlwaysNil()
@Test func withoutALocationItRests()
@Test func nextChangeFindsEveryBoundary()          // 10 min before, at the prayer, 2 h after Isha, Fajr
```
- [ ] **Step 2: Run (FAIL), implement, run (PASS).**
- [ ] **Step 3: Draw the four shapes** from `comp()` in the mockup, in a 74 × 80 box, readable at 20 pt. Glow opacity: resting 0.45, before prayer 1, with dhikr 0.8, asleep 0.1 with the whole drawing at 42%.
- [ ] **Step 4: Build `Companion`,** which posts one request: priority `companion`, wings only, `untilWithdrawn`, `wait(until: nil)`, `unlessNotchHidden`, never on the lock screen. One timer, set to `nextChange`; no timer for "never". It recalculates on wake, on a clock change and when the city or prayer settings change. The chosen motion runs for 3 s when the mood changes and for as long as a dhikr shows, then stops completely. Reduce Motion: brightness only.
- [ ] **Step 5: Render** four shapes × four moods at 20 pt and 74 pt. Expected: section 3 of the mockup.
- [ ] **Step 6: Measure idle CPU** of the closed notch for 60 s with `top -l 61 -s 1 -pid <pid>`, for this build and the one before the phase, companion resting, same conditions. Expected: averages within 0.2 points. If it cannot be run without a visible notch, add it to the user's trial list.
- [ ] **Step 7: Commit** "Add the companion".

### Task 9: Settings → Look, and the whole check

**Files:**
- Create: `boringNotch/Sakina/Look/LookSettingsView.swift`
- Modify: `SettingsView.swift` (a "Look" entry before "Prayer"), `SettingsNavigation.swift` (`showLookSettings()`), `Localizable.xcstrings`, `README.md`

- [ ] **Step 1: Build it** in the mockup's order. Island styles and the 11 clocks are picked from small live previews, not a text menu, and "Clock on Home" has an Off choice. Changes apply at once.
- [ ] **Step 2: Build and render** ar and en, light and dark system appearance. Expected: every row of section 5 of the mockup.
- [ ] **Step 3: Whole-feature check.** Package tests and a Release build pass, and `python3` finds no new key in `Localizable.xcstrings` without `en` and `ar`. Compare every section 1–3 surface with the mockup side by side.
- [ ] **Step 4: Commit** "Add the Look settings", then the final review and the PR.
- [ ] **Step 5: The user's trial.** The four styles on the real notch, Glass over a white window and while opening and closing on the built-in display, a style change while open, the companion over an evening, the adhan and a song with the companion on, and idle CPU if Step 6 of Task 8 was not measured.
