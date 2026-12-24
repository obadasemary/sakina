# Sakina phase 6: the look

Date: 2026-12-24. Status: waiting for the user's approval.
Parent design: `2026-12-22-sakina-design.md`. Mockup: `../mockups/2026-12-24-phase6-look.html`
(live: language, time of day, island style, colour and font can be changed).

## Intent and why

Give Sakina a look of its own, better than NotchAR's and not a copy of it. It
covers NotchAR features 2 (YouTube), 3 (island styles), 12 (clocks) and 22
(companion), in Arabic and English.

NotchAR's look is neutral black, white or grey cards with a green accent, 11
common clock layouts, and a companion picked from 24 stock icons.

## The idea: the sky of your day

Sakina already knows where the day stands between Fajr and Isha. The look comes
from that:

- **Sky colour.** One accent moves through the day: blue-violet at Fajr, peach at
  sunrise, sky blue at Dhuhr, amber at Asr, coral at Maghrib, violet at night.
- **Horizon line.** A thin line at the bottom of the open notch runs from Fajr to
  Isha, with a dot for each of the five prayers and a marker for now. Outside
  those hours the marker rests at the end (after Isha) or the start (before Fajr).
- **Shapes from our own heritage:** crescent, eight-point star, astrolabe,
  mashrabiya, prayer beads, square Kufic, lantern.

With no location set there are no prayer times: the accent is gold, the horizon
line is hidden, and Horizon, Astrolabe and Until prayer show "Choose your city".

## Goals

- Every style is readable: 4.5:1 contrast for text at any time of day.
- All 11 clocks are correct in Arabic and English, in 215 x 118 points.
- An idle closed notch costs no more CPU than it does today.

## Non-goals

- User-made themes, and importing clock faces or artwork.
- A YouTube browser, search, sign-in, playlists or downloads in the notch.
- A new app icon. The crescent and its gold stay.
- The lock screen (phase 7).

## Anti-goals

- Anything traced or copied from NotchAR: artwork, layouts, wording.
- A companion that nags, looks sad or comments on missed worship.
- Decoration that makes the time harder to read.
- Breaking YouTube's terms.

## Approaches

1. **Semantic colours, edited where the open notch draws (our pick).** Views ask
   for "ink", "secondary", "card", "control" and "accent"; the island style
   supplies them. About 15 upstream files get small colour edits, which makes
   merging upstream slightly harder.
2. **Invert the colours for the light style.** Almost no edits, but it also
   inverts album art, the camera and video. Rejected.
3. **Style only our own pages.** No upstream edits, but Home, Shelf and Calendar
   would stay black inside a light notch. Rejected.

For the artwork: drawn in SwiftUI code (our pick), Lottie or image files, or
system symbols. Code scales, tints, follows the time of day, and is ours under
GPL-3.0. Stock symbols are what NotchAR does.

## Island styles

| Style | Look |
|---|---|
| Night (default) | True black |
| Morning | Warm paper with navy text, not plain white |
| Glass | Blurred desktop under a dark tint, about 80%, so text stays readable over a white window. Solid when Reduce Transparency is on |
| Sky | The colour of the sky now. NotchAR has nothing like it |

The closed notch is always black, so it stays one piece with the camera. The
style appears as the notch opens, and the camera area stays black inside it.
Album art and video never change colour.

## Clocks

Horizon (default), Digits, Crescent, Astrolabe, Star, Beads, Mashrabiya, Square
Kufic, Water clock, Makkah, Until prayer. The mockup is the reference for each.

- Colour: follows the sky, or gold, sea, rose, sand. Font: Plain, Rounded, Plex.
  Square Kufic has its own numerals, so the font changes only its small text.
- The Hijri date is on every clock except Until prayer and Horizon, where a
  click shows it. It uses the existing Hijri day setting.
- Digits, and the 12 or 24-hour format, follow the app's language and region as
  the prayer times do now.
- In Arabic, layouts and timelines (Horizon, Beads, Mashrabiya, progress lines)
  run right to left. Clock hands and the astrolabe always turn clockwise.
- Crescent uses the Hijri day, so it is a drawing of the month, not a moon
  sighting.
- No seconds. Clocks update once a minute, and only while the notch is open.
- The clock takes the end column of Home (right in English, left in Arabic), 215
  points wide, which the calendar uses when it is turned on. The calendar is off
  by default, so for most people the clock is new there and the music player gets
  narrower. The clock can be turned off.
- With the calendar on, a small button switches between the two and Sakina
  remembers the choice. People who use the calendar now start on it.
- While the camera mirror is open the clock hides.
- The clock is one reusable card, so phase 4's Today view can show it.

## Companion

A small lantern, drawn for Sakina. No face and no living creature, which also
suits people who avoid drawings of living beings. Three more shapes: Crescent,
Star, Palm. The user picks shape, light colour, movement (sway, breathe, still)
and when it appears: always, with reminders and before prayer, or never.

| State | What it does |
|---|---|
| At rest | Quiet light, still. Moves for about 3 seconds when it changes state |
| 10 minutes before a prayer | Brightens until the adhan |
| Dhikr reminder | Sways while the phase 2 reminder shows. If music or a timer has its place, the dhikr still shows, without the lantern |
| Two hours after Isha until Fajr | Dims |

It uses phase 2's reminder schedule and texts, with no second timer and no new
religious text. Default: always. It replaces upstream's "not human face" option.
With Reduce Motion on, only its brightness changes.

## YouTube panel

Checked on 2026-12-24 against YouTube's Developer Policies and Required Minimum
Functionality. What they require, and what we do:

| Rule | In Sakina |
|---|---|
| No background player: it must be on the screen being viewed | Closing the notch, locking or sleeping pauses the video. No audio-only mode |
| Nothing in front of any part of the player | Buttons, resize corners and alerts sit outside it. Its corners are not rounded |
| Player at least 200 x 200; 480 x 270 recommended | Opens at 480 x 270. Resizes at 16:9 from 356 x 200 up to what fits the screen |
| Do not change the player, its links or its ads | Official embedded player, no ad blocking, no injected styles |
| Identify the app | `Referer: https://io.github.obadasemary.sakina` |
| Agreement and links before use | A first-use page with YouTube's terms, Google's privacy policy and ours. Nothing loads from YouTube before "Agree" |
| No API key in an open-source project | No key, so no search inside Sakina |

- **Playing:** copy a link and click "Play copied link", or drag a link onto the
  YouTube page. A link dragged onto the closed notch goes to the Shelf, as now.
  The clipboard is read only on that click. "Search YouTube" opens the
  browser. This also fits the notch never taking the keyboard.
- **While a video plays the panel stays open** when the pointer leaves, which is
  the point of watching while you work. Close, or a swipe up, pauses it.
- **Adhan** pauses the video and shows in the header, above the player. The video
  resumes after it if the panel is still open, as music does.
- **Recent:** up to 8 videos, stored on this Mac, removed after 30 days, with a
  button to clear them.
- Videos whose owner blocks embedding show YouTube's own message and "Open in
  YouTube".
- The feature can be turned off in Settings, which removes its tab.

**Known gap.** The policy also says apps must look up whether each video is
"Made for Kids". That needs an API key. Sakina has no tracking of any kind, which
is what the lookup is there to switch off, but it does not meet the rule to the
letter. Our pick is to ship without the lookup and say so here; the alternative
is a key added at release time.

NotchAR shows a browsable YouTube grid inside the notch. We do not match that.

## What we need from other phases

**Phase 4, notch slot arbiter**

Checked against phase 4's draft, `2026-12-24-sakina-notch-slot-design.md`. We need
one request, and no change to that draft:

| Field | Value |
|---|---|
| Priority | `companion`, wings only |
| Content | One drawing on the leading side, as wide as the closed notch is high minus 12 |
| Duration | Until withdrawn; its state changes in place |
| When blocked | Waits, with no end time |
| Visibility | Unless the notch is hidden |

The dhikr reminder keeps its own `reminder` request in the row.

Two more from phase 4: room for the clock card in Today, and a tab place for
YouTube.

**Open notch size.** It is one fixed size today, 640 x 190. If no earlier phase
adds a size per page, phase 6 does.

**Phase 7** may reuse the clock card and the companion drawing.

**Privacy policy.** Phase 6 writes it as `PRIVACY.md`, shown inside the app, and
the user approves it. YouTube stays off in any release until then.

## How it is built

- `SakinaKit` gets the rules, with tests: sky colour by time, contrast, horizon
  position, clock geometry, time-to-prayer wording, companion state, and reading
  a video ID from a link.
- The app side goes in `boringNotch/Sakina/Look/` and `boringNotch/Sakina/YouTube/`.
- Two spikes come first: glass behind a clipped, animated notch on macOS 14 and
  26, and the YouTube player accepting our Referer (error 153 if it does not).
- Order: colours and styles, clocks, companion, YouTube. YouTube can move to a
  later update without holding the rest.

## Done when

- Every surface matches the mockup in Arabic and English.
- A test checks contrast for each style at every minute of the day, with Glass
  over a white and over a black desktop.
- Idle CPU with the companion on matches the build before this phase.
- A video plays, resizes, and stops when the notch closes; nothing overlaps it.
- With YouTube off or not agreed to, no request goes to YouTube or Google.

## Left to the builder

Type names, view structure, exact curves and animation timings.
