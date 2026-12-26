# Sakina Phase 6: The Look Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give Sakina its own look: four island styles, 11 clocks and a lantern companion that follow the sky of the day.

**Architecture:** Colours, sky, clock geometry, wording and companion state are pure code in `SakinaKit`, covered by `swift test`. The app side is thin SwiftUI in `boringNotch/Sakina/Look/`. Views read one `LookPalette` from the environment; its default is Night, so anything drawn in the closed notch stays as it is.

**Tech Stack:** Swift 6, SwiftUI, AppKit, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase6-look-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase6-look.html`
**Status:** approved by the user on 2026-12-24. Code waits for the coordinator, after 4a, 3, 4b to 4e and 5.

## Two pull requests

- **6a, the island:** Tasks 1 and 3, and the Look settings page with style, colour and horizon line (Task 9, Step 1a). Usable alone.
- **6b, clocks and companion:** Tasks 4 to 8 and the rest of Task 9.

## What main changed (checked on 2026-12-26 against fddf023)

- **More pages to colour.** Prayer → Quran (radio, surahs, verses), Today → Overview, Tasks, Focus, Habits and History, Tools → Clipboard, and verses or lyrics on Home. Phase 5's second PR adds Tools → System and Shortcuts. All use the fixed `Color.prayer…` values, `dayFocus` or `HabitColor`.
- **Coloured text now sits straight on the background and on coloured pills.** Calculated for a whole day, the fixed green, orange, red and habit colours drop to about 1.3 to 3.7:1 on Morning and 1.6 to 4.2:1 on Sky, and text on Sky's old white 20% controls to 3.9:1. Task 1 therefore adapts each colour to the surface under it, and controls in Glass and Sky are now black 42%.
- **Solid black fades** in `ScrollArea`, `HabitsView`'s pinned day row and the calendar would show as dark bands on the other styles. Task 3 removes them.
- **The closed notch has moved out of `ContentView`** into `NotchSlotController` and `Notch/Activities/`. The old face is `FaceActivity`, posted from `NotchActivities.start()`.
- **Already there, so use it:** `PrayerTimeText.length(minutes:)` gives correct Arabic for the time left, `PlannerServices.wait(until:)` waits on the app's clock, `NotchMotion` handles Reduce Motion, `ProgressTrack` and `CountRing` draw progress, `scripts/localization/check_arabic.py` and `scripts/performance/measure.py` do two of our checks.
- **No room for the clock card in Today.** Overview's cards fill the height and its first line already shows the time. The clock is on Home only.
- **No new tab.** Five tabs of 34 pt fit beside the camera; a sixth would shrink them to about 29 pt.

## Global Constraints

- Start only when the coordinator gives the turn, after rebasing the unpushed branch on `origin/main`. Phase 5's second PR lands first: check its `Tools` pages and `Settings` changes against the file list of Task 3.
- Do not add a tab or widen one.
- The companion goes through phase 4's `NotchSlotController`. No other code decides what the closed notch shows.
- The closed notch and the camera cutout are always black. Album art and the camera are never recoloured.
- Text contrast is at least 4.5:1 in every style at every minute, on every surface, with Glass over white and over black. Marks and fills that carry meaning reach 3:1.
- Defaults: Night, horizon line on, Horizon clock on, sky colour, Plain font, Lantern, gold light, sway, always.
- With no location: gold accent, no horizon line, and Horizon, Astrolabe and Until prayer show "Choose your city".
- Clocks have no seconds, update once a minute, and only while the notch is open. (Overview's countdown keeps its seconds.)
- All artwork is drawn in code. No SF Symbol, image or Lottie file for a clock or the companion.
- No religious text is added. The dhikr comes from phase 2's reminder.
- YouTube is postponed (see the spec). Nothing for it is built, and section 4 of the mockup is skipped.
- Digits and hour format come from `PrayerTimeText`; the date from `HijriDate` with `Defaults[.hijriDayOffset]`; the current time from `WorshipServices.currentDate`, so `--now` works.
- Every new string has `en` and `ar` in `boringNotch/Localizable.xcstrings`, in formal Arabic as the rest of the app; the mockup's captions are explanations, not copy.
- Files in `boringNotch/Sakina` join the target by themselves: no project file edits for them.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. Follow the shared build rules in `.superpowers/coordination.md` (20 GiB free, one build at a time).
- "Render" means drawing the real view off screen at its real size in Arabic and English and comparing it with the mockup at the same time of day. The rendering code is never committed. Glass does not render off screen: its parts were checked in Task 2, and the real notch is on the trial list.
- Never show a second Sakina window or touch the user's app, `/Applications/Sakina.app`. A check that needs the real notch goes on the user's trial list in Task 9.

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
    public enum Surface: CaseIterable, Sendable { case background, card, control, selected, current }
    public let surface: Surface                               // .background unless changed
    public func on(_ surface: Surface) -> LookPalette
    public var ink, secondary, accent: RGB                    // adapted to `surface`
    public func readable(_ color: RGB) -> RGB                 // the same colour, moved until text on `surface` is >= 4.5
    public func visible(_ color: RGB) -> RGB                  // the same, for marks and fills, >= 3
    public func ink(on fill: RGB) -> RGB                      // black or white, whichever reads better
    public let background: [RGB]                              // one, or top and bottom for Sky
    public let backgroundOpacity: Double                      // 0.8 for Glass, else 1
    public let line: Layer                                    // Layer { color: RGB; opacity: Double }
    public func fill(of surface: Surface) -> Layer?           // nil for .background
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
| Glass | 181F2C at 80% | FFFFFF | E2E6ED | black 22% | white 26% | black 42% |
| Sky | sky top to bottom | FFFFFF | DCDFEA | black 30% | white 26% | black 42% |

Colours: gold E8C36A, sea 7FD0C4, rose F0A0A8, sand D9C4A0. In Morning any accent is mixed 60% with 3A1F2E.

`selected` (a chosen pill) is the accent at 25% in Night and Morning, and the control fill in Glass and Sky. `current` (the prayer or task of now) is 16301E in Night, 34C759 at 18% in Morning, and 16301E at 60% in Glass and Sky. `readable` and `visible` move a colour toward white, or toward 3A1F2E in Morning, by the smallest amount that passes on the worst point under it: all of Sky's height, Glass over white and over black, and a pill both on the background and on a card. `ink`, `secondary` and `accent` go through `readable` too. With `sky == nil`, the accent is gold and the Sky style uses the halfway-to-Fajr background.

- [x] **Step 1: Write the failing tests:**

```swift
@Test func keyMomentsHaveTheirExactColors()          // Cairo, 24 December 2026, each of the 8 rows
@Test func colorsNeverJumpBetweenTwoMinutes()        // every channel moves < 0.05 a minute, Fajr to next Fajr
@Test func horizonStartsAtFajrAndRestsAfterIsha()    // 0, 0.5 halfway, 1 at Isha, 1 at 00:30, 0 at the next Fajr
@Test func ishaAfterMidnightStillWorks()             // isha at 00:40, all six ascending
@Test func missingOrCrossedTimesGiveNoSkyDay()       // asr missing; asr offset past maghrib; next day empty
@Test(arguments: IslandStyle.allCases, LookColor.allCases)
func textIsReadableAllDay(style: IslandStyle, color: LookColor)
// each minute × each Surface: ink, secondary, accent and readable(green, dayFocus, red, 8 habit colours) >= 4.5
// visible(the same colours) >= 3; ink(on:) >= 4.5 on each of those fills
// Sky sampled from 0% to 100% of its height; Glass over white and over black
@Test func readableKeepsAColourThatAlreadyPasses()
@Test func readableColoursNeverJumpBetweenTwoMinutes()   // < 0.05 a minute, in Sky
@Test func morningIsTheOnlyLightStyle()
```
- [x] **Step 2: Run, expect FAIL** ("cannot find 'SkyDay' in scope").
- [x] **Step 3: Implement.** Find the smallest passing amount by bisection, so colours glide instead of stepping. If a surface cannot pass even at the end of the mix, change that surface's fill and list it in the commit body.
- [x] **Step 4: Run, expect PASS.**
- [x] **Step 5: Commit** "Add the sky colours and island palettes".

### Task 2: Spike: glass in the notch (done 2026-12-25)

Glass stays. A separate trial app, never merged, ran the notch shape, sizes, springs, `compositingGroup` and shadow over white, black and moving stripes on macOS 26.7, with six arrangements of `NSVisualEffectView`, `NSGlassEffectView` and SwiftUI's `glassEffect`.

- [x] **Result:** open and still, all six blur the desktop and clip cleanly. With the 80% tint, secondary text measured 9.5:1 or better on all three backdrops. The corners stayed round and nothing flashed in the recorded opening and closing frames.
- [x] **Choice:** `NSVisualEffectView` with `.behindWindow`, `.hudWindow`, `.active` and dark aqua, on every macOS version. It goes inside the existing background, under the 181F2C tint, clipped by the existing `clipShape`: no `maskImage`, no availability check, no change to `ContentView`'s structure. Its blur is softer than `NSGlassEffectView`'s, so text behind it distracts less, and all versions look alike.
- **Fallback:** if it misbehaves in the real notch window, use `NSGlassEffectView` in the same place on macOS 26 and keep this one on 14 and 15.
- **Not proven, so check in Task 9:** the blur of `NSVisualEffectView` while the notch is moving (the recording method drew it flat), the real notch window with its own level and space, a Retina display, and macOS 14 and 15.

### Task 3: Island styles in the app

**Files:**
- Create: `boringNotch/Sakina/Look/{LookState,IslandBackground,HorizonLine,LookStyle}.swift`
- Modify, shell: `ContentView.swift`, `Sakina/Settings/SakinaDefaults.swift`, `Sakina/Worship/WorshipNotchState.swift` (its `Scope` reports open and closed), `components/Notch/BoringHeader.swift`, `components/Tabs/TabSelectionView.swift`
- Modify, shared parts: `Sakina/PageRail.swift`, `Sakina/Worship/{ScrollArea,NotchMenu,PageMessage,CountRing,ProgressTrack,NotSavingText}.swift`, `Sakina/Notch/NotchAlertParts.swift`, `Sakina/Day/{RoundArrow,OverviewCard,TaskAlertViews}.swift`, `Sakina/Prayer/AdhanAlertViews.swift`
- Modify, Prayer tab: `Sakina/Prayer/PrayerTabView.swift`, `Sakina/Worship/{MyDayView,AdhkarView,TasbeehView}.swift`, `Sakina/Quran/{QuranPageView,StationGrid,SurahPicker,RecitationView,VerseView,LiveMark}.swift`
- Modify, Today tab: `Sakina/Day/{OverviewView,OverviewClock,HistoryView,TasksView,FocusView,FocusProgressView,FocusWeekView,HabitsView,HabitDetailView,TaskEntryView,TaskEntryPanel}.swift`
- Modify, Tools tab: `Sakina/Tools/ClipboardPageView.swift`, and phase 5's `SystemPageView.swift` and `ShortcutsPageView.swift`
- Modify, Home and upstream: `components/Notch/NotchHomeView.swift`, `Sakina/Quran/TrackTextView.swift`, `components/Calendar/BoringCalendar.swift`, `components/Shelf/Views/{ShelfView,ShelfItemView,FileShareView}.swift`, `components/HoverButton.swift`, `components/Live activities/{OpenNotchHUD,BoringBattery}.swift`, `components/Webcam/WebcamView.swift`
- Leave alone: the wings in `Notch/Activities/` and `LinkCleanedActivity` (always on black), `QuranArtwork` (album art), Settings pages (they keep `Color.prayer…`), `EmptyState` and `BoringExtrasMenu` (nothing shows them)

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
struct LookStyle: ShapeStyle {                                 // reads \.look where it is drawn
    enum Role { case ink, secondary, accent, line, readable(RGB), visible(RGB) }
}
extension ShapeStyle where Self == LookStyle { static func look(_ role: LookStyle.Role) -> LookStyle }
extension View { func lookSurface(_ surface: LookPalette.Surface, in shape: some InsettableShape) -> some View }
                                                               // draws the fill, and sets \.look to palette.on(surface) inside
struct IslandBackground: View { let isOpen: Bool }             // black while closed
struct HorizonLine: View { let day: SkyDay; let now: Date }
```
- Defaults keys: `islandStyle`, `showsHorizon`, `lookColor`.

- [x] **Step 1: Build `LookState`.** `Scope` counts open notches, since each display has its own. It waits for the next minute with the app's clock, as `PlannerServices.wait(until:)` does, only while a notch is open, and at once when the notch opens, the Mac wakes, or when style, colour, location, clock or Reduce Transparency changes. Reduce Transparency makes the Glass background fully opaque.
- [x] **Step 2: Wire `ContentView`.** `.background(.black)` becomes `IslandBackground`. While open, set `\.look` to the current palette and the colour scheme to light for Morning; while closed, both stay Night and dark. Background and content change in the existing open animation. The first-launch hello stays on black.
- [x] **Step 3: Replace fixed colours,** one commit per group in the file list, shared parts first. White text → `.look(.ink)`, grey and `prayerSecondary` → `.look(.secondary)`, `prayerGold` → `.look(.accent)`, card, control, chosen and current backgrounds → `.lookSurface`. Green, `dayFocus`, red and habit colours → `.readable` as text and `.visible` as marks, with `ink(on:)` for a symbol on top. The song's own colour on the artist and slider goes through `readable` and `visible` instead of `ensureMinimumBrightness`. `MarqueeText` and `CustomSlider` take a `Color`, so their callers read `\.look`. Keep white over album art, camera and thumbnails, and black for the cutout. Views shared with the closed notch need no switch: there `\.look` is Night. Delete `Color.prayer…` values that nothing uses.
- [x] **Step 3a: Remove the solid fades.** `ScrollArea` fades its bottom with its mask, as its top does now, and loses `background`. `HabitsView`'s day row moves above the `ScrollArea` and loses its black background, keeping its columns aligned with the rows when they scroll. The calendar's two side fades become a mask.
- [x] **Step 3b: The task entry window** follows the look too, with Glass drawn solid, and takes the palette of the moment it opens.
- [x] **Step 4: Add `HorizonLine`** 1 pt above the bottom edge, inset 28 (4 and 26 touched the page content), on every open page: a 2 pt line, 6 pt dots, a 9 pt marker, right to left in Arabic. It takes no clicks and is one accessibility element: "Next prayer: Maghrib, 5:01 PM".
- [x] **Step 5: Build and render** all four styles × ar and en for: Home (nothing playing, a song, verses, lyrics, live radio), Calendar, Shelf (empty and full), Prayer (times, my day, adhkar, tasbeeh, Quran stations, surahs and a playing surah), Today (Overview with a running task, History, Tasks, Focus running, Habits with all eight colours, habit detail), Tools (clipboard covered, empty and full, System, Shortcuts), the header with each alert, and the task entry window. Render Sky at Dhuhr and at Maghrib, its lightest moments. Render with every scroll area in the middle of its content. Expected: section 1 of the mockup, no white-on-paper text, album art unchanged, no dark band at a scroll edge, and Night as in a render made before this task except for the horizon line and the two approved values (secondary A0A0A6 instead of 8E8E93, card 161618 instead of 1C1C1E).
- [x] **Step 6: Check the edits are complete.** `grep` finds no `.white`, `.black`, `.gray`, `Color(white:` or `Color.prayer` in the listed files except over artwork, camera and cutout, each named in the report.
- [x] **Step 7: Commit** "Add the four island styles and the horizon line".

### Task 4: Clock rules

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Look/{ClockStyle,ClockGeometry,SquareKufic}.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/{ClockGeometryTests,SquareKuficTests}.swift`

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
public enum SquareKufic { public static func rows(for character: Character) -> [[Bool]]? }   // 7 × 5
```

- [x] **Step 1: Write the failing tests:**

```swift
@Test func handsAtQuarterToThree()                // 14:45 → 82.5 and 270
@Test func noonIsOnTopOfTheAstrolabe()            // 12:00 → 0, 18:00 → 90, 00:00 → 180
@Test func sunRunsFromSunriseToMaghrib()          // sunrise → (true, 0); one minute after Maghrib → night, near 0
@Test func moonRunsFromMaghribToTheNextSunrise()  // continues past midnight and past the next Fajr
@Test func beadsAtMidnightAndNoon()               // 00:00 and 12:00 → 11 done, 0
@Test func moonPhases()                           // day 1 → 0, day 15 → 0.474, day 30 < 1
@Test func everyDigitHasAKuficShape()             // 0–9 and ٠–٩ are 7 × 5; all ten differ in each set
```
- [x] **Step 2: Run, expect FAIL.**
- [x] **Step 3: Implement.** Until prayer uses `PrayerTimeText.length(minutes:)`, with minutes rounded up as Overview does, so it never reads zero. Kufic shapes are the `K` tables in the mockup's script. After midnight and before sunrise, `sun` uses the ending day's Maghrib and the coming sunrise (`SkyDay.nextSunrise`). After the next Fajr, `skyDay` belongs to the new day, so `sun` takes night progress from `previousMaghrib`.
- [x] **Step 4: Run, expect PASS.**
- [x] **Step 5: Commit** "Add the clock rules and square Kufic digits".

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

- [x] **Step 1: Build `ClockCard`,** redrawn by the minute `LookState` already waits for, with `WorshipServices.currentDate` as now. `time` is the Mac's time zone; prayer times and the Hijri date use the prayer city's. A 24-hour region has `period == nil` and the clocks leave no gap. For a clock that needs prayer times with `day == nil`, show `PageMessage` with "Choose your city", or with Overview's "Prayer times aren't available for this location." when a city is set (the far north, some weeks a year). Horizon and Until prayer show the Hijri date for 4 s when clicked. VoiceOver reads one element: time, weekday, Hijri date.
- [x] **Step 2: Build the six clocks.** Positions and sizes are the numbers in the mockup's `C.digits`, `C.horizon`, `C.crescent`, `C.makkah`, `C.until` and `C.kufic`, drawn in a 215 × 118 box. Makkah uses `Asia/Riyadh`; its second row is the Mac's time, labelled with the city, or "Here" / "هنا" when the city is in another time zone. Square Kufic draws the digits `PrayerTimeText` returns. Plex uses `Font.dhikr`'s font. Text shrinks to 70% before it truncates. The time left may take two lines ("٣ ساعات و٢٠ دقيقة").
- [x] **Step 3: Build and render** each clock, ar and en, at 05:20, 12:00, 15:11, 17:05 and 00:30; also 24-hour format, Arabic in Algeria, a Mac on London time with Cairo as the city, no location, all three fonts, and Hijri days 1, 8, 15, 22 and 29 for Crescent. Expected: section 2 of the mockup, nothing clipped at 22:58 or "٢٩ جمادى الآخرة ١٤٤٨".
- [x] **Step 4: Commit** "Add the clock card and six clocks".

### Task 6: The five drawn clocks

**Files:**
- Create: `boringNotch/Sakina/Look/Clocks/{AstrolabeClock,StarClock,BeadsClock,MashrabiyaClock,WaterClock}.swift`, `boringNotch/Sakina/Look/KhatamShape.swift`

**Interfaces:**
- Consumes: `ClockContext`. Produces: `KhatamShape: Shape`, two squares 45° apart, used again in Task 8.

- [x] **Step 1: Build them** from `C.astrolabe`, `C.star`, `C.beads`, `C.lattice` and `C.water` in the mockup. Hands and the astrolabe turn clockwise in both languages; beads and lattice cells fill from the reading side. The astrolabe's five arcs come from `SkyDay.times`; `dayAngle` wraps at 360, so an arc whose end is smaller than its start (Dhuhr before noon) needs 360 added to its end. Water is `minute / 60` high and does not animate.
- [x] **Step 2: Build and render** as in Task 5, plus minutes 0, 1, 59 and hours 12 and 1. Expected: the mockup; 0 cells at :00 and 59 at :59.
- [x] **Step 3: Commit** "Add the astrolabe, star, beads, lattice and water clocks".

### Task 7: The clock on Home

**Files:**
- Modify: `boringNotch/components/Notch/NotchHomeView.swift`, `SakinaDefaults.swift` (`homeColumn: HomeColumn`, `.clock` or `.calendar`), `Localizable.xcstrings`
- Create: `boringNotch/Sakina/Look/HomeColumnView.swift`

- [x] **Step 1: Build `HomeColumnView`,** 215 wide, in the calendar's place. Clock only, calendar only, or both with a small switch button that saves the choice. Neither: no column. With the camera open the clock hides and the calendar keeps its 170 pt.
- [x] **Step 2: Keep the calendar for people who use it.** On the first launch of this version, `homeColumn` is `.calendar` if `showCalendar` is on, else `.clock`; saved once and never recomputed.
- [x] **Step 3: Build and render** Home ar and en: each of the four cases, camera open, a long song title, verses, synced lyrics and live radio, with five player buttons. Expected: section 1 of the mockup; the player's controls stay usable at the narrower width.
- [x] **Step 4: Commit** "Show the clock on Home".

### Task 8: The companion

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Look/CompanionMood.swift`, `boringNotch/Sakina/Look/Companion/{CompanionActivity,CompanionView,LanternShape,CompanionShapes}.swift`
- Modify: `SakinaDefaults.swift` (`companionShape`, `companionLight`, `companionMotion`, `companionPresence`), `Sakina/Notch/Activities/NotchActivities.swift` (registers and starts it), `Sakina/Worship/DhikrReminder.swift` (tells the companion when a dhikr shows and ends), `SakinaKit/Notch/ExistingActivities.swift` and `ExistingActivitiesTests.swift` (`.companion` replaces `.face`, same priority, places and visibility)
- Delete: `Sakina/Notch/Activities/FaceActivity.swift`, the `showNotHumanFace` key and its row in `SettingsView.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/CompanionMoodTests.swift`

**Interfaces:**
- Consumes: `NotchSlotController.post`, `withdraw`, `register`; `DhikrReminder.didShow()` and `didEnd()`.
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

- [x] **Step 1: Write the failing tests:**

```swift
@Test func brightensTenMinutesBeforeEachPrayer()   // 16:51 → beforePrayer, 17:01 → resting; not before sunrise
@Test func sleepsTwoHoursAfterIshaUntilFajr()      // but beforePrayer in the last ten minutes before Fajr
@Test func dhikrWinsOverOtherMoods()               // also over asleep
@Test func whenNeededAppearsOnlyThen()             // resting and asleep → nil
@Test func neverIsAlwaysNil()
@Test func withoutALocationItRests()
@Test func nextChangeFindsEveryBoundary()          // 10 min before, at the prayer, 2 h after Isha, Fajr
```
- [x] **Step 2: Run (FAIL), implement, run (PASS).**
- [x] **Step 3: Draw the four shapes** from `comp()` in the mockup, in a 74 × 80 box, readable at 20 pt. Glow opacity: resting 0.45, before prayer 1, with dhikr 0.8, asleep 0.1 with the whole drawing at 42%.
- [x] **Step 4: Build `CompanionActivity`,** a `NotchActivityContent` that posts one request: priority `companion`, wings only, `untilWithdrawn`, `wait(until: nil)`, `unlessNotchHidden`. It returns `.sides` with the drawing leading and nothing trailing. Music, a focus timer and keep-awake outrank it, so it waits behind them. It is not in any screen's `allowedWhileLocked`. One timer, set to `nextChange`; no timer for "never". It recalculates on wake, on a clock change and when the city or prayer settings change. The chosen motion runs for 3 s when the mood changes and for as long as a dhikr shows, then stops completely. Reduce Motion: brightness only.
- [x] **Step 5: Render** four shapes × four moods at 20 pt and 74 pt. Expected: section 3 of the mockup.
- [ ] **Step 6: Measure idle CPU** of the closed notch for 60 s with `scripts/performance/measure.py idle --pid <pid>`, for this build and the one before the phase, companion resting, same conditions. Expected: the script's limits hold and the averages are within 0.2 points. If it cannot be run without a visible notch, add it to the user's trial list.
- [x] **Step 7: Commit** "Add the companion".

### Task 9: Settings → Look, and the whole check

**Files:**
- Create: `boringNotch/Sakina/Look/LookSettingsView.swift`
- Modify: `SettingsView.swift` (a "Look" entry before "Prayer"), `SettingsNavigation.swift` (`showLookSettings()`), `Localizable.xcstrings`, `README.md`

- [x] **Step 1a (PR 6a): Build the page** with island style, colour and horizon line, then the render of Step 2 for them, the final review and the PR.
- [x] **Step 1b (PR 6b): Add the rest** in the mockup's order. Island styles and the 11 clocks are picked from small live previews, not a text menu, and "Clock on Home" has an Off choice. Changes apply at once.
- [x] **Step 2: Build and render** ar and en, light and dark system appearance. Expected: every row of section 5 of the mockup.
- [x] **Step 3: Whole-feature check.** Package tests and a Release build pass, and `python3 scripts/localization/check_arabic.py` passes. Compare every section 1–3 surface with the mockup side by side.
- [x] **Step 4: Commit** "Add the Look settings", then the final review and the PR.
- [ ] **Step 5: The user's trial.** The four styles on the real notch, Glass over a white window and while opening and closing on the built-in display, a style change while open, each tab in Morning by eye, the companion over an evening, the adhan and a song with the companion on, and idle CPU if Step 6 of Task 8 was not measured.
