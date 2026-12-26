# Performance

The limits are in the [phase 8 plan](superpowers/plans/2026-12-24-sakina-phase8-release.md), part C. CPU is a share of one core.

## 2026-12-27, before 1.0

Measured on an Apple M4 Pro with macOS 26.7.3. These numbers come from a Release build of main with phases 3 to 7 plus the changes below. It ran in a copy with its window off the screen and stand-ins for the music app, the clock's city and the lock screen, so the installed Sakina and your music were not touched. Each row is one app process over 30 to 45 seconds, unless the row says otherwise. The media helper adds about 7 MB and almost no CPU. Work that macOS does for the app in its own processes, such as putting windows on the screen, is not counted.

| State | CPU | Memory | Limit |
|---|---|---|---|
| Idle, notch closed, companion shown, 5 minutes | 0.01% | 27 MB | 0.5%, 120 MB |
| Idle, notch closed, companion off, 5 minutes | under 0.01% | 25 MB | 0.5%, 120 MB |
| Music playing, notch closed, 5 minutes | 0.1% | 29 MB | 3%, 150 MB |
| Quran radio (Cairo, muted), notch closed | 2.9 to 3.2% | 38 MB | 3%, 150 MB |
| Open, Home, music playing | 3.0 to 4.6% | 42 MB | 10%, 200 MB |
| Open, Home, music with a long title that scrolls | 4.0 to 7.2% | 37 to 41 MB, once 156 MB | 10%, 200 MB |
| Open, Home, paused with a long title that scrolls | 5.3% | 37 MB | 10%, 200 MB |
| Open, Home, nothing playing, or paused with a short title | 0.03% | 39 MB | 10%, 200 MB |
| Open, Quran page with the radio on | 3.5% | 44 MB | 10%, 200 MB |
| Open, any other page | at most 0.7% | 36 MB | 10%, 200 MB |

Opening and closing the notch 250 times across all five tabs left memory at 51 MB, the same as after the first 100. The 0.1.2 DMG is 21.7 MB; the limit is 40 MB.

The radio is at its limit and sometimes 0.2 points over it. Nearly all of that is receiving and decoding the stream inside macOS's own player, since the same closed notch with music costs 0.1%. It was left as it is.

The one 156 MB reading was not explained. It did not come back in later runs.

### What changed

The long title was over the CPU limit. The other two were under it, but they spent power on a picture that was not moving.

| State | Before | After |
|---|---|---|
| Open, Home, long title that scrolls | 7.5 to 12.8%, 162 to 168 MB | 4.0 to 7.2%, 37 to 41 MB, once 156 MB |
| Open, Home, paused, short title | 4.2 to 5.2%, up to 60 redraws a second | 0.03%, none |
| Open, Home, nothing playing | 2.5%, 10 redraws a second | 0.02%, none |

- The player's controls were drawn through an extra Metal layer, which was redrawn for every step of a scrolling title. The layer is gone. Screenshots from before and after looked the same by eye.
- The progress bar kept asking for new frames while nothing moved. For a paused track whose player reports a speed of zero, it asked for as many as the screen could show. It now asks only while a track is moving.

The bars beside the notch, the companion and the media helper were also checked, and none needed a change. A long title still scrolls while the track is paused.

### Still to measure on the running app

An off-screen window is not a real screen: a display that refreshes 120 times a second can cost more. Before the release, run `scripts/performance/measure.py` on the signed build:

1. `idle --seconds 300`, with the companion on, then off.
2. `music`, with the notch closed and a real player.
3. `radio`, with sound.
4. `open`, once on each tab: on Home with a long song title, and on the Quran page with the radio on.
5. `idle --start-memory <MB from step 1>`, after 8 hours of normal use.
