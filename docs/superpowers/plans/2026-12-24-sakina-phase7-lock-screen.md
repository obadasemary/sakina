# Sakina Phase 7: Lock Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show the song, radio, timer, headphones, charging and adhan beside the camera while the Mac is locked, with nothing private and no harm when macOS changes.

**Architecture:** On lock the normal notch is destroyed and a separate, display-only window takes its place; on unlock the reverse. The window draws only `LockScreenItem`, a closed type in `SakinaKit`. Phase 4's arbiter picks the winner by `id`; phase 7 turns that `id` into an item. SkyLight is reached through one optional function table, guarded by one saved state.

**Tech Stack:** Swift 6, SwiftUI, AppKit, CoreAudio, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase7-lock-screen-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase7-lock-screen.html`

## Changes on 26 December 2026

Task 1 shipped in PR #5 and the `CGSSpace` lookups in PR #6. Phases 3 to 6 are on `main`. Where the tasks below differ from this section, this section wins.

- **No package and no Advanced switch are left to remove.** PR #5 removed both. The old switch's stored value still decides the first state.
- **The allowed activities come from the facts, not from the switches alone.** `LockScreenItem.activities(showing:_:)` runs at every pass of the arbiter, so a late prayer notice, a low battery or a paused song cannot take the place of something that may show, and cannot be used up unseen.
- **A focus session is `FocusController.shared.tracker.session`,** with the ids `focusTimer` and `focusFinished`. A stopwatch counts up, so the timer has three states: `left(until:)`, `spent(since:)` and `paused(at:)`.
- **Songs and Sakina's own audio share the id `music`.** The Quran player decides between the song and the radio symbol.
- **A cover shows only when its artwork came from the music app that is playing.** Artwork arrives later than the app's name, so `MusicManager.artworkBundleIdentifier` records where it came from.
- **The lock windows also close while the displays or the Mac sleep and while another user is active,** so a prayer alert is not spent on a dark screen. Sleep also clears the mark.
- **Headphones count as connected once per connection.** `HeadphoneDetector` gets the connected devices too, so choosing them again as the output is not an alert. On a Mac whose jack is a data source of the built-in output, `HeadphoneMonitor` also listens for that source, and the output counts as headphones only while something is plugged in.
- **The switches are separate `Defaults` keys** (`lockScreenMedia`, `lockScreenTimer`, `lockScreenHeadphones`, `lockScreenCharging`, `lockScreenAdhan`, `lockScreenCover`), like the other pages. `LockScreenPreferences` is only a value passed to the rule, and lives in `LockScreenItem.swift`.
- **The headphones alert also shows on the unlocked notch,** with its own switch in Alerts.
- **The view takes a `LockScreenDisplay`** (frame, notch size, camera or not), and `MusicAppCover.swift` finds music apps.
- **Go or no-go.** The user's check that a window shows on the real lock screen was not run. The feature is off by default, and the check moves to the user's list.

## Before starting

- The coordinator has given the turn, phases 3 and 4 are merged, and the unpushed branch is rebased on `origin/main`.
- **Go or no-go.** The user has run the one-minute check in the spec. If the notch did not show on the lock screen, do Task 1 only, remove the Advanced switch, and stop.
- **Phase 4's merged API** still has `NotchActivityID`, `NotchScreen.isLocked`, `NotchSlotLayout.wings` and `.sharedTimer`. Its draft is the source for those names; if the merged names differ, update this plan's Interfaces first.

## Global Constraints

- The lock window ignores the mouse and never becomes key. It has no buttons.
- Never on the lock screen: song title, artist, lyrics, station, reciter, surah, timer or task name, headphones' name, city, or any activity not in `LockScreenItem`.
- Off by default. With the feature off, no SkyLight function is called.
- SkyLight return values are logged and never used to decide.
- Space level 400. One space for the life of the process; a new window for every lock and after every screen saver.
- Always solid black, in the closed notch's height. Nothing drops below it.
- No new permission, no network request, no new package. SkyLightWindow is removed.
- `en` and `ar` values for every string in `boringNotch/Localizable.xcstrings`. Digits and times come from `PrayerTimeText`.
- Files in `boringNotch/Sakina` join the target by themselves. The only project file edit is removing the package.
- Never lock the user's Mac, and never open a second Sakina with a visible window. Views are checked with the off-screen harness.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `swift test --package-path Packages/SakinaKit`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. Check for 20 GiB free and no running `xcodebuild` first.

## Review Focus

1. **A display is connected while locked.** The normal notch does not come back, whether the feature is on or off. Pinned in Tasks 1 and 5.
2. **Sakina starts or restarts while the Mac is already locked.** Only the lock window may appear. Pinned in Tasks 1 and 5.
3. **Lock and unlock in quick succession.** The last event wins: never two notches, never none. Pinned in Task 5.
4. **Sakina is quit normally just after locking.** It is not mistaken for a crash. Pinned in Task 3.
5. **The timer or the song ends while locked.** The window updates or disappears, and does not keep an old time. Pinned in Tasks 2 and 5.

## Files

| File | Responsibility |
|---|---|
| `Packages/SakinaKit/Sources/SakinaKit/LockScreen/LockScreenItem.swift` | What may show, and the rule from winner to item |
| `…/LockScreen/LockScreenPreferences.swift` | The per-item switches and the allowed activities |
| `…/LockScreen/LockScreenGate.swift` | On, off, unavailable, turned off by itself |
| `…/LockScreen/SkyLightFunctions.swift` | The five private functions, each looked up |
| `…/LockScreen/HeadphoneDetector.swift` | When headphones have just connected |
| `boringNotch/Sakina/LockScreen/ScreenLock.swift` | Locked or not, from launch on |
| `boringNotch/Sakina/LockScreen/LockScreenController.swift` | Windows through lock, unlock, screen saver, display changes |
| `boringNotch/Sakina/LockScreen/LockScreenWindow.swift`, `LockScreenView.swift` | The window and what it draws |
| `boringNotch/Sakina/LockScreen/HeadphoneMonitor.swift` | CoreAudio listener, posts to the arbiter |
| `boringNotch/Sakina/Settings/LockScreenSettingsView.swift` | The settings page |

---

### Task 1: The normal notch never exists while locked

Closes the leak on its own. It can ship before the rest.

**Files:**
- Create: `boringNotch/Sakina/LockScreen/ScreenLock.swift`
- Modify: `boringNotch/boringNotchApp.swift` (`onScreenLocked` to `disableSkyLightOnAllWindows`, `createBoringNotchWindow`, `applicationDidFinishLaunching`, `adjustWindowPosition`, the `.toggleNotchOpen` shortcut), `boringNotch/components/Notch/BoringNotchSkyLightWindow.swift`, `boringNotch/Sakina/Worship/DhikrReminder.swift`, `boringNotch.xcodeproj/project.pbxproj`, `Package.resolved`

**Interfaces:**
- Produces:
```swift
@MainActor final class ScreenLock {
    static let shared: ScreenLock
    private(set) var isLocked: Bool                 // seeded from CGSSessionScreenIsLocked
    func start(onChange: @escaping @MainActor (Bool) -> Void)
}
```

- [ ] **Step 1: Build `ScreenLock`.** Seed from `CGSessionCopyCurrentDictionary`, then follow `com.apple.screenIsLocked` and `com.apple.screenIsUnlocked`. Call `onChange` only when the value changes. Move `DhikrReminder`'s own copy of the lookup to it.
- [ ] **Step 2: On lock,** whatever the setting: close every view model (`vm.close()` and each in `viewModels`), `cleanupWindows()`, `cleanupDragDetectors()`. **On unlock:** `adjustWindowPosition(changeAlpha: true)`, `setupDragDetectors()`.
- [ ] **Step 3: Guard creation.** `adjustWindowPosition`, `setupDragDetectors`, the direct window creation in `applicationDidFinishLaunching` and the `.toggleNotchOpen` handler return at once while `ScreenLock.shared.isLocked`. No other path may reach `createBoringNotchWindow` while locked: `grep -n "createBoringNotchWindow(" boringNotch/boringNotchApp.swift` shows only guarded calls.
- [ ] **Step 4: Remove the old way.** Delete `enableSkyLight`, `disableSkyLight`, `undelegateWindow`, the `isScreenLocked` property, the `import SkyLightWindow` and the package from the project and `Package.resolved`. Hide the Advanced switch; its stored value stays. `grep -rn SkyLightWindow boringNotch boringNotch.xcodeproj` finds only the class name `BoringNotchSkyLightWindow`, kept so upstream merges stay easy.
- [ ] **Step 5: Check without locking.** Build. In the off-screen harness, set the lock state by hand and call `screenConfigurationDidChange()`, `adjustWindowPosition()` and the shortcut handler: `windows` is empty and `window` is nil each time. Set it back: exactly one window per chosen display, closed, even when the notch was open before.
- [ ] **Step 6: Commit.** `Keep the full notch off the lock screen`

### Task 2: What may show

**Files:**
- Create: `LockScreenItem.swift`, `LockScreenPreferences.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/LockScreenItemTests.swift`

**Interfaces:**
- Consumes: `NotchActivityID`, `NotchSlotLayout` (phase 4), `SakinaPrayer`.
- Produces:
```swift
public enum LockScreenTimer: Equatable, Sendable { case running(until: Date), paused(remaining: TimeInterval) }
public enum LockScreenItem: Equatable, Sendable {
    case song(showsCover: Bool, timer: LockScreenTimer?)
    case radio(timer: LockScreenTimer?)
    case timer(LockScreenTimer)
    case timerFinished
    case headphones
    case charging(percent: Int)
    case adhan(SakinaPrayer, at: Date, isSounding: Bool)
}
public struct LockScreenPreferences: Codable, Equatable, Sendable {
    public var showsMedia, showsTimer, showsHeadphones, showsCharging, showsAdhan, showsCover: Bool   // all true
    public func allows(_ id: NotchActivityID) -> Bool
}
public struct LockScreenFacts: Equatable, Sendable {
    public var isMusicApp: Bool
    public var timer: LockScreenTimer?
    public var batteryPercent: Int
    public struct Prayer: Equatable, Sendable { public var prayer: SakinaPrayer; public var time: Date; public var isSounding: Bool }
    public var prayer: Prayer?
}
public extension LockScreenItem {
    init?(layout: NotchSlotLayout, facts: LockScreenFacts, preferences: LockScreenPreferences)
}
```

- [ ] **Step 1: Write the failing tests.**
```swift
@Test func everyAllowedActivityMakesItsItem()        // one row per case, exact values: 82 %, Dhuhr 12:55, 18:32 left
@Test func anUnknownActivityShowsNothing()           // "task-start", "clipboard", "companion", "dhikr" -> nil
@Test func lateNoticeShowsNothing()                  // adhan id with prayer == nil -> nil
@Test func aSwitchedOffItemIsNotAllowed()            // each switch: allows(id) == false, item == nil
@Test func coverNeedsAMusicAppAndTheSwitch()         // (music, on) true; (browser, on) false; (music, off) false
@Test func songAndTimerShareTheWings()               // layout.sharedTimer set -> .song(timer: .running)
@Test func sharedTimerIsDroppedWhenTimersAreOff()    // showsTimer false -> .song(timer: nil)
@Test func aTimerPastItsEndShowsNothing()            // sharedTimer set, facts.timer nil -> .song(timer: nil)
@Test func itemsCarryNoText()                        // Mirror over one value of every case finds no String
```
- [ ] **Step 2: Run.** Expected: they fail to compile.
- [ ] **Step 3: Implement.** Finished focus uses phase 4's own `id` for it; both the running and the finished `id` follow `showsTimer`.
- [ ] **Step 4: Filter before choosing.** While a `NotchScreen` is locked, the arbiter considers only requests whose `id` passes `LockScreenPreferences.allows`. Add `allowedWhileLocked: Set<NotchActivityID>` to `NotchScreen` in phase 4's `NotchSlot`, with these tests beside its own:
```swift
@Test func aTaskAlertDoesNotHideMusicOnALockedScreen()       // timely task + nowPlaying, locked -> wings == music
@Test func aSwitchedOffAdhanDoesNotHideMusicWhenLocked()
@Test func aSkippedAlertIsNotShownLaterWhenTheMacUnlocks()   // headphones, 3 s, skip
```
- [ ] **Step 5: Silent prayer alert.** Test in `PrayerAlertQueueTests`: shown on a locked screen for its 30 seconds, it does not come back as missed; never shown because the switch is off, it does.
- [ ] **Step 6: Run the package tests, then commit.** `Add the closed list of lock screen items`

### Task 3: The gate

**Files:**
- Create: `LockScreenGate.swift`, `SkyLightFunctions.swift`
- Test: `LockScreenGateTests.swift`, `SkyLightFunctionsTests.swift`

**Interfaces:**
```swift
public struct LockScreenGate: Codable, Equatable, Sendable {
    public enum Status: Equatable, Sendable { case off, on, unavailable, offAfterCrash, offAfterUpdate }
    public init(legacySwitch: Bool, major: Int)      // from showOnLockScreen
    public func status(isAvailable: Bool) -> Status
    public mutating func turnOn(major: Int)
    public mutating func turnOff()
    public mutating func launched(major: Int)        // reads the mark and the version
    public mutating func willTouchSkyLight()         // sets the mark
    public mutating func settled()                   // clears it
}
public struct SkyLightFunctions: Sendable {
    public init?(lookup: (String) -> UnsafeMutableRawPointer?)
    public static func system() -> SkyLightFunctions?
    public func makeSpace(level: Int32) -> Int32                       // logs every result
    public func add(windowNumber: Int, to space: Int32)
}
```

- [ ] **Step 1: Write the failing tests.**
```swift
@Test func startsOff()
@Test func theOldSwitchIsKept()                      // legacySwitch true -> .on, false -> .off
@Test func aMarkLeftBehindTurnsItOff()               // willTouch, launched -> .offAfterCrash; turnOn -> .on
@Test func aSettledMarkDoesNot()                     // willTouch, settled, launched -> .on
@Test func quittingWithinFiveSecondsIsNotACrash()    // willTouch, settled (called on terminate), launched -> .on
@Test func aNewMajorVersionTurnsItOffOnce()          // on at 26, launched 27 -> .offAfterUpdate; turnOn(27) -> .on
@Test func aMinorUpdateChangesNothing()
@Test func missingFunctionsWinOverEverything()       // isAvailable false -> .unavailable
@Test(arguments: ["SLSMainConnectionID", "SLSSpaceCreate", "SLSSpaceSetAbsoluteLevel", "SLSShowSpaces",
                  "SLSSpaceAddWindowsAndRemoveFromSpaces"])
func oneMissingFunctionMeansNoTable(name: String)    // lookup returns nil for name -> init returns nil
@Test func thisMacHasEveryFunction()                 // system() != nil: an early warning on a new macOS
```
- [ ] **Step 2: Run.** Expected: they fail to compile.
- [ ] **Step 3: Implement.** `system()` uses `dlopen` on `/System/Library/PrivateFrameworks/SkyLight.framework/Versions/A/SkyLight` with `RTLD_NOW` and `dlsym`. Signatures are those of SkyLightWindow 1.0.0: `SLSSpaceCreate(connection, 1, 0)`, `SLSSpaceAddWindowsAndRemoveFromSpaces(connection, space, [number], 7)`. `makeSpace` sets the level, then shows the space.
- [ ] **Step 4: Credit.** Add SkyLightWindow (MIT, © 2025 Lakr Aream) to `THIRD_PARTY_LICENSES`, with its full notice.
- [ ] **Step 5: Run the package tests, then commit.** `Add a lock screen gate that turns itself off`

### Task 4: Headphones

**Files:**
- Create: `HeadphoneDetector.swift`, `boringNotch/Sakina/LockScreen/HeadphoneMonitor.swift`
- Test: `HeadphoneDetectorTests.swift`

**Interfaces:**
```swift
public struct AudioOutput: Equatable, Sendable {
    public enum Transport: Sendable { case builtIn, bluetooth, other }
    public enum Terminal: Sendable { case headphones, speaker, unknown }
    public var uid: String; public var transport: Transport; public var terminal: Terminal
}
public struct HeadphoneDetector: Sendable {
    public init(current: AudioOutput?)
    public mutating func changed(to output: AudioOutput?) -> Bool      // true: show "Connected"
}
```

- [ ] **Step 1: Write the failing tests.** Headphones means terminal `headphones`, or Bluetooth with terminal `unknown`.
```swift
@Test func connectingBluetoothHeadphonesShows()
@Test func pluggingInWiredHeadphonesShows()
@Test func aBluetoothSpeakerDoesNot()                // bluetooth + speaker
@Test func headphonesAlreadyConnectedAtLaunchDoNot()
@Test func theSameHeadphonesReportedTwiceShowOnce()
@Test func goingBackToTheSpeakersDoesNot()           // and connecting again afterwards does
```
- [ ] **Step 2: Run, see them fail, implement, run again.**
- [ ] **Step 3: Build `HeadphoneMonitor`.** One listener on `kAudioHardwarePropertyDefaultOutputDevice`; read `kAudioDevicePropertyDeviceUID`, `kAudioDevicePropertyTransportType`, and the first output stream's `kAudioStreamPropertyTerminalType` (`hdph`, `spkr`); for the built-in device also the data source `hdpn`. On `true`, post `headphones` to the arbiter: `system`, wings, 3 s, `skip`. The UID stays in memory and is never logged. Its wings follow the mockup's "Headphones" state.
- [ ] **Step 4: Build, then commit.** `Show when headphones connect`

### Task 5: The lock screen window

**Files:**
- Create: `LockScreenController.swift`, `LockScreenWindow.swift`, `LockScreenView.swift`
- Modify: `boringNotch/boringNotchApp.swift` (start it, and `settled()` in `applicationWillTerminate`)

**Interfaces:**
- Consumes: everything above; `NotchSlotController.shared`, `MusicManager.shared`, `BatteryStatusViewModel.shared`, `AdhanController.shared`, phase 4's timer.
- Produces:
```swift
@MainActor final class LockScreenController {
    static let shared: LockScreenController
    func start()
    func lockChanged(to isLocked: Bool)
    func screensChanged()
    func screenSaverChanged(isRunning: Bool)
}
final class LockScreenWindow: NSPanel { init(screen: NSScreen, height: CGFloat) }
struct LockScreenView: View { let item: LockScreenItem; let closedNotchWidth: CGFloat; let hasNotch: Bool }
```

- [ ] **Step 1: The window.** `[.borderless, .nonactivatingPanel]`, clear, no shadow, `ignoresMouseEvents = true`, `canBecomeKey` and `canBecomeMain` false, `canBecomeVisibleWithoutLogin = true`, `level = .mainMenu + 3`, the same `collectionBehavior` as the normal notch window, `sharingType` from `hideFromScreenRecording`. Its frame is the top strip of the display: the widest item's width and the closed notch's height.
- [ ] **Step 2: The view.** One state per row of the spec's table, matching the mockup, right to left in Arabic. The cover is `MusicManager.albumArt`; a music app is one whose `Info.plist` has `LSApplicationCategoryType == "public.app-category.music"`, found by `bundleIdentifier`. Time left redraws once a second, and only while a timer shows. Bars stand still with Reduce Motion.
- [ ] **Step 3: The controller.** On lock with status `.on`: `willTouchSkyLight()`, save it with `UserDefaults.synchronize()`, make the space once, then one window per display that shows the notch when unlocked, order it front, add it to the space. `settled()` after 5 seconds or on unlock, whichever is first. On unlock: close and release every window before the normal notch is built. Set `isLocked` and `allowedWhileLocked` on the arbiter's screens for that time.
- [ ] **Step 4: No item, no window.** The window is ordered out when the item is nil. When one appears again while locked, a new window is made and added.
- [ ] **Step 5: Screen saver and displays.** `com.apple.screensaver.didstart` closes the windows; `com.apple.screensaver.didstop` makes new ones if `ScreenLock.shared.isLocked`. A display change while locked rebuilds the lock windows only.
- [ ] **Step 6: Check the order of events** in the off-screen harness with a stand-in for `SkyLightFunctions`, by calling the controller directly: lock, unlock, lock within 100 ms; start while locked; saver start and stop while locked, and stop after unlocking; display change while locked; song ends while locked. After each: never both kinds of window, and one lock window per display only when locked, `.on`, no saver, and there is an item.
- [ ] **Step 7: Check the look.** Render every mockup state from the real view in Arabic and English, with and without a camera housing, and compare with the mockup. The rendering code is not committed.
- [ ] **Step 8: Commit.** `Show approved items on the lock screen`

### Task 6: Settings

**Files:**
- Create: `boringNotch/Sakina/Settings/LockScreenSettingsView.swift`
- Modify: `SakinaDefaults.swift`, `boringNotch/components/Settings/SettingsView.swift` (new page after Battery, Advanced switch removed), `boringNotch/Localizable.xcstrings`

- [ ] **Step 1: Keys.** `lockScreenGate: LockScreenGate?` (nil until first launch, then made from `showOnLockScreen`) and `lockScreenPreferences: LockScreenPreferences`.
- [ ] **Step 2: The page,** as in mockup sections 4 and 5. The item switches are disabled while the main one is off. Exact text:

| English | Arabic |
|---|---|
| Lock screen | شاشة القفل |
| Show on lock screen | العرض على شاشة القفل |
| Songs and radio | الأغاني والراديو |
| Timer | المؤقت |
| Headphones | السماعات |
| Charging | الشحن |
| Adhan | الأذان |
| Show album cover | عرض غلاف الأغنية |
| Connected | متصلة |
| Done | انتهى |
| Not available on this version of macOS. | غير متاح على هذا الإصدار من macOS. |
| Turned off because Sakina quit while locking. You can turn it on again. | توقّف لأن سكينة أُغلقت أثناء القفل. يمكنك تشغيله مرة أخرى. |
| Turned off after updating to a new macOS. Turn it on to try it. | توقّف بعد التحديث إلى إصدار جديد من macOS. شغّله لتجربته. |

  Where a string already exists in the catalog, reuse its key and its Arabic.
- [ ] **Step 3: Check.** Render the page in five states (off, on, unavailable, after a crash, after an update) in both languages. `LocalizedPairTests` passes.
- [ ] **Step 4: Commit.** `Add lock screen settings`

### Task 7: Failure drills and the user's checks

- [ ] **Step 1: Missing function.** In a temporary build with one name misspelled: the app launches, a simulated lock makes no lock window, and Settings shows "Not available". Not committed.
- [ ] **Step 2: Crash.** With a temporary `abort()` straight after `willTouchSkyLight()` is saved, run the controller in the harness with its own defaults suite. The next start reports `.offAfterCrash`. Not committed.
- [ ] **Step 3: Idle cost.** With the feature off there is no lock window, no timer and no SkyLight call. With it on and unlocked, there is only the audio listener and the event observers.
- [ ] **Step 4: Full package tests and the app build,** then the final review of the branch and the PR against `main`.
- [ ] **Step 5: Hand the build to the user** with the ten phase 7 checks from the spec, one line each. Record every answer. Merge only after they pass on macOS 26.
- [ ] **Step 6: Release note line:** which macOS versions were really tested on the lock screen.

## Outside this plan

`boringNotch/private/CGSSpace.swift` links eight private functions directly, and the notch always uses them: if Apple removes one, Sakina will not open. Making those lookups optional is a separate change for the coordinator to place.
