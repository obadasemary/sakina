# Sakina (سكينة)

[العربية](README.ar.md)

Sakina is a free, open-source macOS app that turns the MacBook notch into a calm, useful space, with prayer times and the adhan, adhkar and tasbeeh, Quran radio, timed tasks, focus timers, habits, an overview of the day, clipboard history, a system monitor, keep awake, one-tap shortcuts, music controls, calendar and reminders, a file shelf and system HUDs.

Sakina is in early development. The latest version is [0.1.10](https://github.com/obadasemary/Sakina/releases/tag/v0.1.10).

## Install

Sakina needs macOS 14 Sonoma or later. [Download Sakina.dmg](https://github.com/obadasemary/Sakina/releases/latest/download/Sakina.dmg), open it and move Sakina to Applications. Or use Homebrew:

```bash
brew install --cask obadasemary/sakina/sakina
```

Sakina can update itself. To look for a new version, choose "Check for Updates…".

## Prayer times

- A Prayer tab in the notch shows today's times, a countdown to the next prayer and the Hijri date.
- At prayer time the notch shows an alert and plays the adhan, pausing your music while it plays. Each prayer can use the adhan, a silent alert or nothing, and the adhan has its own volume.
- "During a macOS Focus" lets you choose: play the adhan, as at first, or show it in the notch without sound. Only the second choice makes macOS ask whether Sakina may see your Focus, and if Sakina cannot tell, the adhan plays. To hear it in one Focus only, such as Work, add Sakina to the allowed apps of that Focus in System Settings. A prayer you set to a silent alert or to nothing stays that way.
- The adhan plays only while Sakina is open and your Mac is awake. If a prayer starts while the Mac is asleep, the notch shows it without sound when the Mac wakes. To open Sakina after a restart, turn on "Launch at login" in Settings. While it is on and macOS lets Sakina run in the background, Sakina also opens again by itself if macOS closes it, for example to free disk space.
- Times are calculated on your Mac. Use your location, or choose a city from the list, which covers Arab League countries, Turkey, London, and the main cities of Germany, Austria, Sweden, Denmark, the Netherlands and Belgium. If you use your location, it is sent to Apple to look up the city name.
- The calculation method follows your country (in London and in six European countries, a timetable used by mosques there), or you can choose one yourself: Egypt, Saudi Arabia, Kuwait, Qatar, the United Arab Emirates, Jordan, Algeria, Tunisia, Oman, Turkey or Muslim World League. You can also use the Hanafi Asr and adjust each prayer by up to 30 minutes.

### Accuracy

The times were compared with official timetables for selected cities in Egypt, Saudi Arabia, Qatar, the United Arab Emirates, Jordan, Algeria, Tunisia, Oman, Turkey, London, Germany, Austria, Sweden, Denmark, the Netherlands and Belgium. Known limits:

- Kuwait has not been checked against an official timetable.
- Egypt was checked for Cairo and Aswan only, Qatar for Doha only, Jordan for Amman only, and Algeria for Algiers and Adrar only.
- In Al Ain, sunrise can be shown 2 minutes late. Sakina calculates for the place where you are, while an official table can cover a whole region, so times away from the main cities can differ by several minutes. In Qatar the difference from the Doha table reaches 5 minutes in the far west.
- In Dubai, Maghrib was 1 minute early on 4 of the 13 days compared.
- In Saudi Arabia, 6 of the 6,570 days checked (18 cities, all of 2027) have a prayer shown 2 minutes early.
- Tunisia was checked for all of 2027 in Tunis only, where Asr can be 2 minutes off. The official Tunisian table has no sunrise. On the few days checked elsewhere, Maghrib was up to 3 minutes early and Fajr up to 5 minutes late around Le Kef, and Maghrib up to 2 minutes early around Tataouine.
- Oman was checked for all of 2027 in Muscat only. Isha was 2 minutes late on 2 days, and Maghrib 1 minute early on 1 day.
- Countries without a method of their own use Muslim World League, which has not been checked against their official times. It adds no safety minutes after sunset, so Maghrib there can be several minutes earlier than the official time. Compare it with your local timetable, and adjust the minutes in Settings if needed.
- In London, up to 30 km from Charing Cross, the automatic method follows the [London Unified Prayer Timetable](https://londonsalahtimes.com/technical), which mosques including East London Mosque and London Central Mosque share. The sun's position and the safety minutes follow its published method. It does not publish a rule for Fajr and Isha, so their distance from sunrise and Maghrib is a close estimate worked out from its tables. The tables themselves are not included. Compared with it for all of 2027 to 2030, sunrise, Dhuhr, Asr and Maghrib were the same every day, Fajr was never more than 1 minute later or 2 minutes earlier, and Isha never more than 1 minute earlier or 2 minutes later. Some mosques in London use other times.
- In Germany, Austria, Sweden and Denmark, the automatic method follows Diyanet's published rule for the north, because the local authority uses the same times: the [unified calendar](https://www.islamiq.de/2022/11/30/muslime-vereinheitlichen-gebetszeiten/) of DITIB and Milli Görüş in Germany, [IGGÖ](https://www.derislam.at/service/einheitliche-gebetszeiten/islamischer-kalender-gebetszeiten/) in Austria, [Islamiska Förbundet](https://www.islamiskaforbundet.se/bonetider/) in Sweden, and [Diyanet](https://minhaj.dk/nye-bonnetider/) in Denmark. In the 50 listed cities of these countries, for all of 2027, Fajr was never more than 1 minute later or 2 minutes earlier, Isha never more than 1 minute earlier or 2 minutes later, Maghrib never early or more than 2 minutes late, and every other time within 1 minute. A few summer days of 2026 in Frankfurt, Aarhus, Odense and Aalborg were also within 1 minute; other years could not be compared, and there a city may differ by several minutes. Each city in the list, and up to 5 km around its place in the list, uses a point matched to that city's table. In other towns this rule can change by up to about 10 minutes between places very close to each other, so there Sakina takes the earlier Fajr and the later Isha of the surroundings, and up to 15 km from a listed city it also counts that city's times. In 19 towns beside listed cities, compared with their own tables for all of 2027, Fajr was never more than 1 minute later but up to 7 minutes earlier, Isha up to 6 minutes later, and Maghrib never early. In a few towns farther away Fajr can be up to about 12 minutes earlier and Isha that much later.
- In the Netherlands, the automatic method follows the times agreed by Dutch imams and mosque federations, published by [Moskeewijzer](https://www.moskeewijzer.nl/times/): Fajr is not before 03:30 in summer and Isha not after 23:30. Compared with its 2026 tables for 6 cities, every time was within 1 minute and Maghrib was never early.
- In Belgium, the automatic method follows the timetable of the [Muslim Executive](https://www.emb-net.be/fr/horaires-des-prieres) for Brussels, moved by whole minutes for other towns as the Executive does. Its summer Fajr and Isha have no published rule, so they are an estimate worked out from half of its days and checked on the rest. Compared with its 2025 and 2026 tables, Fajr was never more than 1 minute later or 2 minutes earlier, Isha was within 2 minutes, Maghrib was never early, and the other times were within 1 minute.
- None of these timetables is included in the app. Some mosques in these countries use other times.
- Elsewhere far from the equator, from about 48° (a little less with some methods), the app does not follow a local authority yet. This includes France, Ireland, Finland, Norway, Canada and Britain outside London, where no single official timetable could be found, read or matched closely enough. There are days around midsummer when the sky never gets dark enough to mark Fajr or Isha. On those days only, the two are estimates: a share of the night taken from the method's angle, such as 18/60 of the night before sunrise for Fajr. This is one estimate among several, and your mosque may follow another. When these days begin and end, Fajr and Isha can each move by about an hour and a half from one day to the next. In the weeks around them both come close to the middle of the night: in Oslo and Paris, Fajr was up to about two and a half hours before Diyanet's table, and Isha up to about two and a half hours after it. Compare them with your local timetable.
- If you choose Turkey's method yourself in the far north, from about latitude 44.5°, it follows [Diyanet's published rule](https://www.awqatsalah.com/sub/34/tespit-kriterleri) for these places. Compared with its 2027 tables for 32 cities, Isha was within 1 minute every day, and Fajr was never more than 1 minute later or 2 minutes earlier. Where the night is shorter than five hours, from about latitude 60°, Diyanet sets sunrise later and Maghrib earlier than the real sunrise and sunset, and this method does the same.

## Worship

The Prayer tab has five pages. Four are for worship, and the fifth is the [Quran](#quran). Icons on its side switch between them, and the tab remembers the last one.

- **Times** shows the prayer times. Once a prayer's time has come, click it to mark it as prayed. Click again to clear the mark.
- **My day** has the regular sunnah prayers, Duha, Witr and any worship you add yourself. It also counts the Quran pages you read today and shows the page you are on.
- **Adhkar** has the morning, evening and after-prayer adhkar, and your own. It shows one dhikr at a time with its source, and each click counts. The morning adhkar open from Fajr until Asr, and the evening adhkar from Asr.
- **Tasbeeh** counts a phrase, with a target of 33, 100 or none, and keeps the total of the day.
- A dhikr reminder can show a short phrase below the notch for 8 seconds, without sound. It is off until you turn it on. Choose how often it comes, from every 15 minutes to every 2 hours, and between which hours. It is skipped while an adhan alert or a system alert (battery, volume or brightness) is showing in the notch, while the notch is open, while an app is full screen, and while the Mac is asleep or locked.
- In Settings, the Worship page has the reminder, your daily Quran pages and current page, the sunnah prayers, extra worship and your own adhkar.
- A day runs from Fajr to Fajr, so Isha or Witr marked after midnight counts for the day before. If you have not set a location, the day changes at midnight.
- Marks and counts are saved on your Mac and are not sent anywhere.

### Texts and sources

- The adhkar come from Hisn al-Muslim by Sa'id ibn Ali ibn Wahf al-Qahtani, through [HisnElMuslim](https://github.com/asellam/HisnElMuslim) by Abdellah Sellam (MIT).
- The morning and evening adhkar were compared with a second copy, [Morning-And-Evening-Adhkar-DB](https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB) by Seen Arabic (MIT). That copy does not have 8 of the 14 after-prayer adhkar, so those 8 were not compared.
- In the adhkar, Ayat al-Kursi and the last three surahs of the Quran are identical to the text of the [Tanzil Project](https://tanzil.net) (CC BY 3.0). The surah names and page numbers are from Tanzil too, with six names respelled for display.
- The adhkar are shown in the IBM Plex Sans Arabic font (OFL 1.1).
- The adhkar are in Arabic in both languages of the app. There is no English translation yet, because the ones we found come from sites that do not state their terms of reuse. We will add one when we have permission.

## Quran

The Prayer tab has a Quran page with two parts, Radio and Surahs. Nothing starts playing by itself.

- **Radio** plays the national Quran stations of Cairo, Jordan, Algeria, Sharjah and Qatar, and 25 stations with one reciter each. Saudi Arabia and Kuwait open the station's official page instead. Live radio has no verses, because no station sends its place in the recitation.
- **Surahs** plays any surah by one of 25 reciters and, for most of them, shows the verse being recited. You can pause, or go to the previous or next verse.
- **Moving in a surah**: drag or click the bar under the verses. While you drag, it shows the time and, for recordings with verse times, the verse. For those you can also click the title to choose a verse by its number.
- **Your place is kept** for each surah and reciter, on this Mac only. When you play the surah again it continues from there, even after you quit Sakina, and "Start over" goes back to the beginning. A surah you finish starts from the beginning.
- Starting a station or a surah pauses your music, and starting music in another app pauses the Quran. The adhan pauses it too, and it comes back after the adhan.
- When a recitation plays in another app, such as Spotify or Music, its verses can show below the artist on Home. This needs a recording Sakina knows: one of the 25 reciters except Abdullah Al-Juhani, with a length within 1 second of the recording Sakina has times for. For any other recording it shows no verses. The same length is a strong sign of the same recording but not proof, so you can turn verses off in Settings.
- **Lyrics** for songs can show in the same place. They are off until you turn them on in Settings, on the "Quran and lyrics" page. Quran text found in lyrics is not shown.

### What leaves your Mac

- When you play a station or a surah, your Mac connects to the server that streams it, as it does when you open a website.
- When lyrics are on, the title, artist, album and length of the song that is playing go to [LRCLIB](https://lrclib.net), with the version of Sakina. With Now Playing as the music source, this covers anything that plays, even a video in a browser. A track recognised as a recitation is not sent.
- Recitations are recognised on your Mac, and nothing is sent for it.
- With Spotify as the music source, the album cover is downloaded from the address Spotify gives for it. With YouTube Music, it comes from the address the YouTube Music app gives.
- To look for an update, Sakina asks GitHub for the list of versions, and the request says which version you have. A new version is downloaded from GitHub too. You can turn off "Automatically check for updates" in Settings, on the About page.
- If you use your location for prayer times, it is sent to Apple to look up the city name.
- If you add your own animation in Settings, on the Appearance page, Sakina downloads it from the address you typed. It comes with no animation of its own that needs a download.
- Every server your Mac connects to can see its IP address, as with any website. Sakina has no analytics and no tracking.

### Sources

- The whole Quran text is Tanzil's Simple text, version 1.1, bundled without changes. Every verse shown during a recitation comes from it.
- The recordings, the times of their verses and the reciters' stations come from [mp3quran.net](https://www.mp3quran.net). Sakina bundles the times and streams the audio. The times are made automatically and can be wrong, so a surah plays without verses when its times do not follow the text or its recording has no exact position.
- The national Quran radio stations belong to their broadcasters. Sakina links to them, and does not record or relay them.
- The lyrics come from [LRCLIB](https://lrclib.net), where users add them. If it has none for a song playing in Music, Sakina shows the lyrics saved in Music. Lyrics are not part of the app.

## Today

The Today tab has four pages: Overview, Tasks, Focus and Habits. Icons on its side switch between them, and the tab remembers the last one.

### Overview

One page shows your whole day.

- It has the date, the Hijri date and the clock, the task whose time is now or the next one, the next prayer with a countdown, your habits, the focus time against your goal, and what is playing. Click a habit's circle to mark it, or a card to open its page.
- The arrows lead to earlier days, back to the first day with something recorded. An earlier day shows the worship you marked, its tasks, its focus time and its habits. You can only read it there, and "Today" leads back.
- A day runs from Fajr to Fajr, as in [Worship](#worship), so between midnight and Fajr the page stays on the day that is ending. Its task still follows your Mac's clock.

### Tasks

A task has a name, a date, a start time and a length of less than 24 hours. Tasks do not repeat.

- The page lists one day's tasks by start time, with arrows to other days. Click the circle to mark a task as done, or its name to edit or delete it. A task whose time is now is highlighted and shows how long is left.
- "New task" opens a small window under the notch to type in. Return saves and Escape closes. You can also set a shortcut that opens it from anywhere. None is set at first.
- When a task starts, the notch shows its name and time for 30 seconds. It waits while an adhan alert is showing, and a task that is over by then is not announced. A task that started while the Mac was asleep is announced when it wakes, if it is still running.
- The alert has no sound until you turn it on, is silent during the adhan, and never pauses your music.
- Tasks follow your Mac's clock, so 11:00 stays 11:00 in another time zone.

### Focus

One session runs at a time, in one of three modes.

- **Pomodoro** has 25 minutes of focus and a 5 minute break, with a 15 minute break after the fourth focus. A break starts by itself, and the next focus waits for your click. You can change these lengths in Settings.
- **Timer** counts down from 5, 10, 15, 25, 45 or 60 minutes, or any length up to 3 hours. **Stopwatch** counts up until you end it.
- A running session shows its time beside the camera. "Start focus" in a task's alert starts a Pomodoro with the name of the task.
- When a focus, a break or a timer ends, the notch shows an alert for 30 seconds, with a sound. The sound is on until you turn it off, is silent during the adhan, and never pauses your music. If an adhan alert is showing, this one waits for up to 10 minutes.
- When the Mac sleeps or you quit Sakina, a Pomodoro or a stopwatch pauses until you resume it. A timer keeps its end time. If it ended less than 10 minutes before the Mac wakes or Sakina opens, you still get the alert.
- The page shows the focus time of today against a daily goal, 2 hours at first, and of the last seven days. Breaks, pauses, and time while the Mac is asleep or Sakina is closed do not count, and less than a minute is not kept.
- Focus time belongs to the day it started in, from Fajr to Fajr, as in [Worship](#worship). Resuming a paused session on a later day counts the rest for that day.

### Habits

A habit is daily, and either done or not done.

- The page lists your habits with the last seven days and the current streak. Click a day to mark it or clear it. Click a name for its current and longest streak and its last 30 days.
- A streak counts the days marked in a row. It holds while today is still open. Days before you added the habit are blank and never break a streak.
- A day runs from Fajr to Fajr, as in [Worship](#worship), so a habit marked at 00:30 counts for the day that is ending.
- You add, edit, order and remove habits in Settings, each with a name and one of eight colors. Removing a habit hides it from today on, and past days keep it.

### Alerts, settings and storage

- The alerts work only while Sakina is open. They are not macOS notifications.
- In Settings, the Today page has the task alert and its sound, the focus and break lengths, the sound when time is up, the daily goal, your habits and the shortcut.
- Tasks, focus time and habits are saved on your Mac and are not sent anywhere.

## Look

The Look page in Settings changes how the open notch looks, the clock on Home and the companion in the closed notch. The closed notch is always black, like the camera area.

- **Island style** is Night (black), Morning (light), Glass (see-through), Sky or Yellow (bright yellow with dark text). Sky takes its colors from the time of day at your city, from Fajr to Isha. Glass is solid when "Reduce transparency" is on in your Mac's Accessibility settings.
- **Color** is the color of the chosen icons and the countdown. It follows the sky, or stays gold, sea, rose or sand. Yellow has its own color, so the setting is dimmed there.
- **Wide size** opens the notch at 55% to 85% of your screen's width, 70% at first, with the pages of a tab side by side. It is never narrower than 822 points, so on a small screen the lowest widths can look the same. It is off until you turn on "Wide size" under "Open notch". A button beside the camera then switches between the wide and the normal size, and the notch opens at the one you used last. In the wide size, opening by hover takes 0.3 seconds longer.
- **Columns** in the wide size are yours to order in Settings: drag a row, or use its arrows. Home starts with your music, a clock, what is next, and your habits and focus. It can hold any page from the Prayer, Today and Tools tabs, and the shelf. On the Today tab, History takes the place of Overview and shows your earlier days. Pages that do not fit become icons on the side of the last column.
- **Horizon line** runs along the bottom of the open notch from Fajr to Isha, with a dot for each prayer and a marker for now. It needs your city, and you can turn it off.
- **Clock on Home** has 11 styles: Horizon, Digits, Crescent, Astrolabe, Star, Beads, Mashrabiya, Square Kufic, Water clock, Makkah and Until prayer. The time is your Mac's, and the Hijri date is your city's and changes at Fajr, as on the Prayer tab. Click Horizon or Until prayer to see that date. Horizon, Astrolabe and Until prayer need your city.
- If the calendar is on too, a small button on Home switches between the clock and the calendar. If you already used the calendar, Home opens on it.
- **Companion** is a small lantern, crescent, star or palm beside the closed notch. It brightens in the last ten minutes before each prayer, moves while a dhikr shows, and dims from two hours after Isha until shortly before Fajr. You choose its light, its movement and when it appears, or turn it off. Music, a focus timer and keep awake take its place while they run. With "Reduce motion" on, only its brightness changes.

## Lock screen

Sakina can show a few things beside the camera while your Mac is locked. This is off until you turn it on in the Lock screen page in Settings.

- **What it shows** is what is playing, a focus timer, headphones that just connected, charging, and a prayer whose time has come. Each has its own switch. Headphones and charging also need their switch in Alerts, and what is playing needs "Show music live activity" in Media.
- **What it never shows** is a song's title, artist or lyrics, a station, a reciter, the name of a task, of your headphones or of your city, your clipboard, or the companion. The album cover shows only for music apps, and has its own switch.
- It is for looking only. It has no buttons, and clicks and keys never reach it.
- It goes away while the display sleeps, while the screen saver runs and while another user is using the Mac.
- Apple has no public way to do this, so Sakina uses a private part of macOS. It turns itself off after an update to a new major version of macOS, or if Sakina quits unexpectedly while locking, and Settings says why. It has not been tried yet on a real lock screen with this version.

## Tools

The Tools tab has three pages: the clipboard, the system monitor, and shortcuts with keep awake. Clipboard history and link cleaning are both off until you turn them on.

### Clipboard history

- The page lists up to 20 of the last texts, links and images you copied, or fewer when there are large images. Click one to copy it again, or right-click to remove it. "Pause" stops recording and link cleaning until you click "Resume", even after a restart, and "Clear all" empties the list, and the clipboard too if it still holds something from it.
- The history is kept in your Mac's memory only. Sakina never saves or sends it, and it is gone when you quit Sakina. Items are removed after a day, or after an hour or only when you quit, as you choose.
- Each time the notch opens on this page, the items stay covered until you click, so nobody sees them by accident. They are covered when the Mac locks too.
- Text is kept without its fonts and colors. Files, texts over 200 KB and images over 10 MB are not recorded.

### What is not recorded

- Copies that their app marks as private, as password apps usually do, and copies from another device, such as your iPhone.
- Copies made while an app on the "Never record from" list is in front. The list starts with Passwords and its menu bar item, System Settings, Keychain Access, 1Password and Bitwarden, and you can change it.
- Text that looks like a card number or a secret key, or that has a secret key after a name, such as `API_KEY=…`, unless you turn this off.
- Anything Sakina is not sure about, such as a copy of a kind it does not know. This leaves out some harmless copies too.
- No app can recognise every password. One copied from an app that does not mark it, and that is not on the list, is recorded like any other text. This can include a password manager's extension inside a browser. Remove it from the history, or pause before you copy it. A password copied from the Passwords item in the menu bar may not be recognised either.

### Link cleaning

- When you copy a link, Sakina takes out the parts that only track you, such as `utm_source` and `fbclid`, and puts the clean link on the clipboard, when it can do so safely. The notch says so for 3 seconds, unless you turn off "Cleaned links" in the Alerts settings. "Copy original link" in the history brings the first link back, and so does "Undo" when only link cleaning is on.
- It works on your Mac, without opening the link or using the internet. Signed links, such as private downloads, links inside a longer text and links copied together with other content, such as an image or a longer formatted text, are left as they are. A copied link whose formatting only shows that same link loses the formatting.
- It works without the history, and then only the last cleaned link is remembered.

### Permission and settings

- macOS can ask before Sakina reads what you copy. Choose "Always Allow", or it asks again.
- While history or link cleaning is on, Sakina checks once a second whether you copied something. With both off, or while paused, it does not check.
- In Settings, the Tools page has both switches, how long to remember, the apps to leave out, a button to clear the history and your shortcuts.

### System monitor

- The page shows how busy the processor is, how much memory is in use and its pressure, the network speed down and up, and the battery with its charge cycles. A Mac without a battery shows the first three.
- It reads them every 2 seconds, and only while the page is open. Nothing is saved or sent.

### Keep awake

- Keeps your Mac and its screen awake for 30 minutes, 1 hour, 2 hours, or until you stop it. A cup in the notch shows that it is on, unless something more important is there, such as music.
- It ends by itself when the time is up, when you quit Sakina, and when the battery falls under 20% without a charger. It never starts by itself. The screen stays on too, which uses more battery.

### Shortcuts

- Up to 8 tiles, each one a shortcut from Apple's Shortcuts app, an app or a web link. Click a tile to run it. Add, rename, reorder and remove them in the Tools settings.
- If a shortcut could not run, its tile says so the next time you open the page. A tile whose shortcut or app is gone is dimmed until you remove it.

### Alerts

- The Alerts page in Settings has switches for these alerts: the start of a task, the charger with Low Power Mode, low battery at 20% and 10%, fully charged, AirDrop, cleaned links, headphones that connect and the end of keep awake. It also leads to the adhan and dhikr reminder settings.
- "Fully charged" and "AirDrop" are off until you turn them on. The AirDrop alert says when a file from the shelf finishes sending. It has not been tried with a real device yet.
- If you had turned the power notifications off before, the three battery alerts stay off.

## Languages

Sakina is in English and Arabic.

In Arabic, the notch and the Settings window are right to left, even if your Mac is in another language.

## Roadmap

Done:

1. Prayer times and the adhan
2. Worship: adhkar, tasbeeh, the dhikr reminder, and prayer and Quran marks
3. Quran radio, with verses and lyrics beside what is playing
4. Productivity: one priority order for what the closed notch shows, timed tasks with a start alert, focus timers with a daily goal, habits with streaks, an overview of the day and a history of earlier days
5. Utilities: clipboard history with link cleaning, a system monitor, keep awake, one-tap shortcuts, and one page to choose alerts
6. Look: five island styles, 11 clocks, a companion and a wide size
7. Lock screen: what is playing, the timer, headphones, charging and the adhan

Next:

8. Release 1.0: an adhan that respects Focus, a full pass over Arabic and English, a performance budget and a review of the religious content

Postponed: a YouTube panel.

## Requirements

- macOS 14 Sonoma or later
- Xcode 26.3 or later to build from source

## Building from source

```bash
git clone https://github.com/obadasemary/Sakina.git
cd Sakina
xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build
```

The app is built at `build/dd/Build/Products/Debug/Sakina.app`.

To publish a version, see [Releasing Sakina](docs/release.md).

## Based on Boring Notch

Sakina is a fork of [Boring Notch](https://github.com/TheBoredTeam/boring.notch) by TheBoredTeam and its contributors. Most of the app is their work.

## License

Sakina is licensed under [GPL-3.0](LICENSE). Third-party licenses are listed in [THIRD_PARTY_LICENSES](THIRD_PARTY_LICENSES).
