# Sakina phase 7: lock screen

Date: 2026-12-24. Status: approved by the user on 2026-12-24.
Parent design: `2026-12-22-sakina-design.md`. Mockup: `../mockups/2026-12-24-phase7-lock-screen.html`.

## Intent and why

NotchAR feature 13: the notch keeps working while the Mac is locked, with the
song, radio, timer, headphones and charging beside the camera. A locked Mac is
one that other people can look at and touch, so the same feature must not become
a way to read the owner's day.

## Feasibility

**Answer: possible and shippable, but only through a private API, so it is an
opt-in extra that may stop working after any macOS update.**

How sure we are of each point: **checked** (here, today), **reported** (by
someone else, linked), **not tested**.

### What it can show

- Any window of ours, at any size, above the lock screen. The app keeps running
  while the Mac is locked, so content stays live. (Reported: upstream ships it.)
- The window can receive the mouse. (Reported:
  [boring.notch#914](https://github.com/TheBoredTeam/boring.notch/issues/914).)
- It cannot show anything while the display is off or the Mac is asleep, or
  before the first login after a restart, when the app is not running.
- Apple has no public API for this. Public Now Playing and notifications are drawn
  by macOS in its own places, and cannot put a timer or charging beside the notch.

### How it works

SkyLight is the private framework behind macOS windows. The app creates a "space"
at level 400 (the lock screen is 300) and moves a window into it. Five functions.
The app gets lock and unlock from two undocumented system notifications,
`com.apple.screenIsLocked` and `com.apple.screenIsUnlocked`.

### macOS versions

| macOS | State |
|---|---|
| 14, 15 | Not tested. Sakina allows macOS 14. Atoll, which uses the same calls, lists 14.6 as its minimum and Notchlight lists 15, but that is not a test |
| 26 | All needed functions exist on 26.7.3 (checked). Atoll's maintainers say it works on 26 (reported). Seeing it on this Mac's lock screen needs the user |
| 27 | Works, but `SLSShowSpaces` returns meaningless numbers. Apps that treated them as errors showed nothing ([NUEM#6](https://github.com/tgtools123/NUEM/issues/6), [mininotch#1](https://github.com/andrefongkc-cyber/mininotch/pull/1), reported) |

### Notarization

**It passes.** Atoll 3.1.0 and the current Notchlight are both accepted by
Gatekeeper on this Mac as `Notarized Developer ID`, and both contain these exact
SkyLight function names (checked with `spctl` and `strings`; neither app was run).
Atoll carries no special entitlement for it. Sakina's own notarization is still to
be run, once there is a Developer ID. The Mac App Store would refuse it, and we do
not ship there.

Two differences from Atoll: Sakina is sandboxed and Atoll is not. Upstream ships
this feature sandboxed, so we expect no problem, but it is part of the user's
first check.

### How it fails when Apple changes it

| Change | With upstream's code today | With this design |
|---|---|---|
| A function is removed | Sakina crashes the first time the Mac locks: the package calls it without checking that it exists | The setting is disabled with a short reason. Nothing else changes |
| Return values change (27) | No effect, they are ignored | No effect, they are ignored |
| The calls stop having an effect | Nothing on the lock screen | The same. The app cannot detect this, so it cannot report it |
| A function changes its parameters | Possible crash at every lock | At most one crash, then the feature turns itself off |

In all of these macOS still locks and unlocks: the password field belongs to
another process. If Sakina crashes, its window disappears with it.

### Problems in the code we inherited

1. **The whole notch goes on the lock screen, still interactive.** With "Show notch
   on lock screen" on, hovering opens it, with the calendar, reminders, files,
   camera mirror, prayer and worship pages, and the Settings menu. Read from the
   code; users report the calendar part in #914. **The setting is off by default but
   it is on in the user's Sakina today.**
2. **Off is not fully off.** If a display is connected or removed while the Mac is
   locked, `screenConfigurationDidChange` builds the full notch again and puts it
   on the lock screen, even with the setting off (read from the code).
3. **Lost clicks after unlocking.** A window that has been on the lock screen can
   keep swallowing clicks around the notch. Only a new window fixes it
   ([boring.notch#1346](https://github.com/TheBoredTeam/boring.notch/pull/1346),
   reported).
4. **Launching while locked** is treated as unlocked: `isScreenLocked` starts false.
5. **Outside this feature:** `boringNotch/private/CGSSpace.swift` links eight other
   private functions directly, and the notch always uses them (checked in the built
   app). If Apple removes one, Sakina would not open at all. Recommended as separate
   work, for the coordinator to place.

## Goals

- Song, radio, timer, headphones and charging beside the camera while locked.
- Nothing private can appear there, by how it is built rather than by hiding it.
- Off by default. When macOS changes, the worst result is that nothing shows.
- Arabic and English, right to left included.

## Non-goals

- Widgets elsewhere on the lock screen: lyrics, large player, weather, calendar.
- Playback buttons on the lock screen, and any unlock animation or Face ID look.
- The screen saver, the login window after a restart, and other users' sessions.
- Headphone battery level (see Our calls).

## Anti-goals

- Anyone learning something about the owner's day from a locked Mac.
- Covering, delaying or taking keys from the password field.
- Problems on the desktop after unlocking.

## Approaches

1. **A separate window made only for the lock screen (the user's choice).** On lock the
   normal notch closes, as it already does when the setting is off. A new small
   window opens that knows only the items in the table below. On unlock it is
   destroyed and the normal notch is built again. It fixes problems 1 to 4. The
   cost is one more window and view to maintain.
2. **Keep upstream's way and hide private parts.** Less code at first, but every
   page added in any phase has to remember to hide itself, one omission is a leak,
   and the lost clicks stay.
3. **Public APIs only.** Safe from macOS changes, but it cannot show anything
   beside the notch, so feature 13 would not be delivered.

## What shows

One item, in the two wings beside the camera, at the closed notch's
height. Nothing drops below the notch, where macOS puts the date and clock. With
nothing to show there is no window.

| Item | One side | Other side | How long |
|---|---|---|---|
| Song | Cover, or a music note if the cover is off | Moving bars | While playing |
| Quran radio | Radio symbol | Moving bars | While playing |
| Timer | Timer symbol | Time left | While running or paused |
| Song or radio, with a timer | Cover or symbol | Time left | While both run |
| Timer finished | Timer symbol | "Done" | 30 s |
| Headphones | Headphones symbol | "Connected" | 3 s after connecting |
| Charging | Bolt, "Charging" | Percent | 3 s after plugging in |
| Adhan | Prayer name and time | Moving level bars | While it sounds, or 30 s with no bars for a silent alert |

"Song" is whatever macOS reports as playing. The cover shows only when it comes from a
known music player: an app whose own category is music. A browser or any other app gets the music note, so a video's
picture never reaches a locked screen.

A silent prayer alert shown here counts as seen. With the feature or its adhan switch
off, it behaves as it does today: a missed notice after unlocking.

The window ignores the mouse completely and never takes the keyboard. The volume
and mute keys are the way to quieten an adhan or a song on a locked Mac.

## What stays hidden

- **Always:** calendar, reminders, tasks and their alerts, habits, focus goal and
  session names, history, clipboard, cleaned links, files and AirDrop, camera, prayer
  marks, worship and adhkar pages, dhikr reminder, late prayer notices, city,
  YouTube, companion, system monitor, shortcuts, tabs and Settings.
- **Of the items shown:** song title, artist and lyrics; station, reciter and surah;
  the timer's name; the headphones' name, which often holds the owner's name.
- An item not in the table cannot reach the window: the window accepts one closed
  type with exactly these cases and these fields. A new item needs a change there
  and a test.

## Settings → Lock screen

- **Show on lock screen**, off by default. It replaces upstream's switch in Advanced
  and keeps its stored value, so whoever had it on keeps it on, with the safe content.
- A switch each for songs and radio, timer, headphones, charging and adhan. All on.
- **Show album cover**, on.
- One line of text when the feature is unavailable or turned itself off, and why.

## Failing safely

- Functions are looked up when needed and each may be missing. Any missing one makes
  the feature unavailable.
- Return values are logged and never used to decide.
- Before touching SkyLight the app saves a mark, and clears it 5 seconds later or on
  unlock. If the app starts and finds the mark, it turns the feature off and says so.
- The choice belongs to the macOS major version it was made on. After moving to a new
  major version the feature is off until the user turns it on again.
- While locked, the normal notch cannot be created by any path. This holds whether
  the setting is on or off. The app also reads the lock state when it starts.
- The screen saver removes the window. If the Mac is still locked when it ends, a new
  window is made, because showing an old one again is reported not to work
  ([Atoll#978](https://github.com/Ebullioscopic/Atoll/issues/978)).
- Display sleep, Mac sleep and another active user remove the window in the same way.
  Mac sleep also clears the mark.

## What we need from other phases

Code starts after phases 3 and 4 are merged, in the coordinator's order.

**Phase 4, the slot arbiter.** Checked against its draft of 2026-12-24
(`2026-12-24-sakina-notch-slot-design.md` on `feature/phase4-productivity`), which is
also waiting for approval. We use it as written: its priority, its durations, and its
sharing of the wings between a song and a timer (still pending there). Two points to
confirm with phase 4:
- When a screen `isLocked`, only the activities phase 7 allows compete. Phase 7 gives
  that list per screen, because it follows the user's switches; it would replace
  `showsOnLockScreen` on each request. A task alert that wins on the desktop must not
  leave an empty notch while music plays.
- The lock window takes only the winner's `id` from the arbiter, never its `AnyView`
  content. Phase 7 builds the picture from its own closed type. An `id` it does not
  know shows nothing, even if that activity opted in by mistake.

From the timer it needs the end date, or the time left when paused.

**Phase 3, the radio.** Whether it is playing, under its own `id`, separate from the
song.

**Headphones.** Phase 4's draft gives this item to phase 7. It is posted to the
arbiter, so the unlocked notch shows it too.

**Phase 6.** The lock-screen notch is always solid black, whatever the island style.

## Our calls (please correct)

- **No headphone battery.** NotchAR draws a ring. macOS has no public way to read it,
  and the likely routes are a Bluetooth permission prompt or undocumented values. We
  show that they are connected, from the audio system, with no permission.
- **Adhan is an addition** to NotchAR's list: the sound already plays while locked,
  with nothing on screen to explain it. The user chose the name and time, with no Stop
  button.
- **The cover shows by default**, for music players only (the user's choice).
- **Displays:** the same ones that show the notch when unlocked. A display without a
  notch gets the small black pill only while there is something to show.
- **We drop the SkyLightWindow package** for a small file of our own with the checks
  above, and credit it (MIT). The package's 1.0.0 has no checks.
- **Hide from screen recording** applies to this window too.

## How it is built

- `SakinaKit`: the allowed items, the rule that turns active items into one of them,
  and the on/off/unavailable state, all tested.
- `boringNotch/Sakina/LockScreen/`: the SkyLight lookup, the window, the view, and the
  lock, unlock, screen saver and display events.
- Upstream files change only where they join: lock handling and window creation in
  `boringNotchApp.swift`, the notch window class, and the Advanced switch.
- The look and the order of events are checked without locking, in an offscreen build
  that is not committed. It has stand-ins for the lock state and SkyLight, and draws
  every item to an image.

## Checks that need the user

We do not lock the user's Mac. Only the user can do these.

**Now, on the build that is running (one minute). This is the go or no-go: if the
notch does not show in step 1, only the fixes for problems 1, 2 and 4 are built.**
1. Play a song and lock. Does the notch show? This proves the private API works on
   macOS 26.7.3 inside our sandbox.
2. Move the pointer over the notch while locked. Does it open, and show the calendar?
3. Unlock and click just left, right and below the notch. Do the clicks work?
4. Then turn off Settings → Advanced → Show notch on lock screen until phase 7 is done.

**On the phase 7 build:**
1. Each item: song, radio, timer to its end, headphones, charger, an adhan.
2. Hover and click on the notch while locked: nothing happens.
3. Type the password, a wrong one first, and use Touch ID: no delay, no lost key.
4. Clicks around the notch after unlocking, ten times in a row.
5. Connect and remove the external display while locked.
6. Close the lid, sleep, wake, and let the screen saver run before unlocking.
7. Lock with the notch open: it is closed, and still closed after unlocking.
8. Switch to another user account and back, if there is one.
9. The setting off: nothing shows, including when a display is connected.
10. macOS 14, 15 and 27, if a Mac with one is available. Otherwise the release notes
    say it was tested on 26 only.

## Done when

- Every state matches the mockup in Arabic and English.
- Tests show that private items and private fields never reach the window's type.
- With a function name changed on purpose, the app runs and the setting explains itself.
- With the mark left behind on purpose, the next launch turns the feature off.
- The user has passed the phase 7 checks on macOS 26.
- With the feature off, no SkyLight function is called.

## Left to the builder

Type names, animations, wing widths, how the audio system tells headphones from
speakers, and the exact wording of the messages.
