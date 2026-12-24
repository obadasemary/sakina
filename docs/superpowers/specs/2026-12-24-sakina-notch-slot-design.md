# The notch slot arbiter

Date: 2026-12-24. Status: **draft, waiting for the user's approval.** The
interface below is stable enough for phases 3, 5, 6 and 7 to cite; lines marked
*(pending)* depend on an open question.
Parent design: `2026-12-22-sakina-design.md`. Mockup, section 1:
`../mockups/2026-12-24-phase4-day.html`. Ships as part 4a.

## Intent and why

The closed notch has one place beside the camera and one line below it. Today an
`if / else` chain in `ContentView` picks what goes there, a second copy of the
chain computes the width, and the dhikr reminder and the adhan each add their own
exceptions. Radio, task alerts, timers, headphones and the companion would each
make that worse. The arbiter replaces the chain: every activity asks for the
slot in the same way, and one tested rule decides.

## Goals

- Adding an activity needs no edit to `ContentView`.
- An interrupted activity comes back by itself.
- One source for both the content and the width.
- The rules live in `SakinaKit` and are tested without the app.

## Non-goals

- Sound. The arbiter never plays, pauses or resumes audio.
- User toggles. An alert that is switched off is never posted by its source.
- Background, color and shape of the island (phase 6).
- Deciding which tab opens.

## Approaches

1. **A list of requests and one rule (proposed).** Sources post and withdraw.
   What shows is always computed from the list, so "resume" needs no code: when
   the winner leaves, the next one is simply the winner.
2. **A stack.** Push on interrupt, pop on end. Breaks when a covered activity ends
   or changes first, which music does all the time.
3. **Extend the `if / else` chain.** The least work now, but the width chain, the
   hover rule and the dhikr exceptions grow with every phase.

## The two places

- **Wings:** beside the camera, at the height of the closed notch.
- **Row:** one line that drops below the camera.

Each place has its own winner. A request that uses both places shows its row only
while it also holds the wings.

When the notch is open, neither place is visible. A request may bring a **header**
view, shown at the end of the open notch's header, as the adhan does now.

## Priority

Highest first.

| Level | Used by | Place |
|---|---|---|
| `system` | Battery now; AirDrop, headphones, cleaned links later | wings |
| `hud` | Volume, brightness, keyboard light, mic | row, or wings with the inline HUD setting |
| `adhan` | Adhan, silent alert, late notice | wings |
| `timely` | Task start, focus or break finished | wings + row *(pending)* |
| `nowPlaying` | Music, Quran radio, the song title line | wings; title line in the row |
| `timer` | Running Pomodoro, timer, stopwatch | wings |
| `companion` | Upstream's face now, the companion in phase 6 | wings |
| `reminder` | Dhikr reminder | row |

`hud` is not in the parent spec's ladder. It keeps the position it has today:
over the adhan for a second and a half, without touching the sound.

Within one level:
- requests that wait are served in the order they came;
- otherwise the newest wins. Between two players, that is the one that started
  playing last, and a playing one beats a paused one;
- posting again with the same `id` updates the request in place.

## Sharing the wings *(pending)*

When the winner is `nowPlaying` and a `timer` is running, the wings are shared:
artwork on one side, remaining time on the other, in place of the sound bars.
Without this, a Pomodoro is invisible to anyone who works with music on. Nothing
else shares.

## What a request says

```swift
public struct NotchRequest: Equatable, Sendable {
    public let id: NotchActivityID            // "adhan", "radio", "timer", …
    public var priority: NotchPriority
    public var places: Set<NotchPlace>        // .wings, .row
    public var lifetime: Lifetime
    public var whenBlocked: WhenBlocked
    public var visibility: Visibility
    public var blocksHoverOpen: Bool          // true when it has buttons
    public var showsOnLockScreen: Bool        // default false

    public enum Lifetime { case untilWithdrawn, seconds(TimeInterval) }
    public enum WhenBlocked { case wait(until: Date?), skip }
    public enum Visibility { case always, unlessNotchHidden, neverInFullScreen }
}
```

- **`lifetime`.** `seconds` starts when the request first becomes visible on any
  screen, not when it is posted.
- **`wait`.** Something higher is showing: keep the request and show it afterwards,
  for its full time, unless `until` has passed. Ongoing activities use
  `wait(until: nil)`.
- **`skip`.** Drop the request if it cannot show now, and drop it when covered.
- **`visibility`.** `unlessNotchHidden` follows the "hide in full screen" setting,
  as music does. `neverInFullScreen` ignores that setting, as the dhikr reminder
  does.
- **`showsOnLockScreen`** is false unless a source opts in, because a task name on
  a locked screen is private.

## Interface

```swift
// SakinaKit: pure, no clock and no timers of its own
public struct NotchSlot: Sendable {
    public mutating func post(_ request: NotchRequest, at now: Date)
    public mutating func withdraw(_ id: NotchActivityID)
    public mutating func update(screens: [NotchScreen], at now: Date) -> [NotchEvent]
    public func layout(on screen: NotchScreen, at now: Date) -> NotchSlotLayout
    public func nextChange(after now: Date) -> Date?
}
public struct NotchScreen: Hashable, Sendable {
    public let id: String
    public var isOpen, isNotchHidden, isFullScreen, isLocked: Bool
}
public struct NotchSlotLayout: Equatable, Sendable {
    public let wings, sharedTimer, row, header: NotchActivityID?
    public let blocksHoverOpen: Bool
}
public enum NotchEvent: Equatable, Sendable {
    case shown(NotchActivityID)
    case ended(NotchActivityID, EndReason)    // expired, skipped, waitedTooLong
}

// App: the only type other phases call
@MainActor @Observable final class NotchSlotController {
    static let shared: NotchSlotController
    func register(_ content: any NotchActivityContent)   // once, at launch
    func post(_ request: NotchRequest)
    func withdraw(_ id: NotchActivityID)
}
@MainActor protocol NotchActivityContent {
    var id: NotchActivityID { get }
    func wingWidth(on vm: BoringViewModel) -> CGFloat    // one side; both are equal
    func leading(on vm: BoringViewModel) -> AnyView
    func trailing(on vm: BoringViewModel) -> AnyView
    func row(on vm: BoringViewModel) -> AnyView?
    func header(on vm: BoringViewModel) -> AnyView?
    func ended(_ reason: EndReason)
}
```

The list of requests is shared by all screens. Each screen computes its own layout,
because one may be in full screen or open while another is not. The controller
keeps one timer for `nextChange`, and none when nothing is due.

## Who owns what

- **Sources** own their data and timing: when a prayer is due, whether a radio is
  playing. `AdhanController` keeps its own queue and posts the current alert only.
- **The arbiter** owns what is visible.
- **Audio** stays with `AdhanController`: it pauses what is playing and resumes it.
  Today it knows only `MusicManager`. Phase 3 makes the radio pausable there; it
  does not detect the adhan through the arbiter. No other alert pauses sound, and
  no alert plays a sound while an adhan is sounding.

## What each phase posts

| Phase | Request |
|---|---|
| 2, existing | Dhikr: `reminder`, row, 8 s, `skip`, `neverInFullScreen` |
| 3 | Radio: `nowPlaying`, wings, until withdrawn, `wait`. A verse line may use the row at the same level |
| 4 | Task start: `timely`, 30 s, waits until the task ends. Focus finished: `timely`, 30 s, waits 10 minutes. Running timer: `timer`, until withdrawn |
| 5 | AirDrop, cleaned link: `system`, wings, 3 s, `skip` |
| 6 | Companion: `companion`, wings, until withdrawn. Island styles wrap the arbiter's view |
| 7 | Headphones and charging: `system`, 3 s, `skip`. Sets `isLocked` on the screen and opts activities in with `showsOnLockScreen` |

A phase that needs something this table cannot express asks for a change here
instead of adding a branch to `ContentView`.

## Reduce Motion

All slot changes go through one place, so 4a also honors the system setting there:
the closed notch fades instead of stretching, opening and closing do not bounce,
and moving titles stand still. Later phases read the same helper.

## Done when

- A table test runs every combination of battery, HUD (inline or not), adhan,
  music, title line, face, hidden, full screen and open through a copy of today's
  chain and through the arbiter, and both choose the same content and width.
- The intended differences are listed in that test, each with a reason. One is
  known: with power notices off, plugging in hides the music for three seconds
  today; it will stay.
- Tests cover: adhan over a task alert and back, a task that ended while waiting,
  two players, a skipped dhikr, and two screens in different states.
- `ContentView` has no branch for a specific activity.
- With nothing posted, the arbiter has no timer.
