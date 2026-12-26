# Sakina phase 8: Release 1.0

Status: approved by the user on 2026-12-24. Phases 3 to 7 are merged, and the app code started on 2026-12-26 from main at 5870b1f, in the order A, C, B. The Homebrew tap of part D is live.

The signed release workflow and in-app updates are done (`docs/release.md`). Four pieces are left. A, B and C change app code, and D does not. Suggested order: A, C, B, then D. The language pass comes after the other code so it covers every new string.

## A. The adhan respects Focus

**Goal:** a setting "Quiet the adhan during Focus", off by default. When it is on and a Focus that silences Sakina is active, the adhan shows in the notch without sound. If the user added Sakina to that Focus's allowed apps, the adhan plays, because they chose to hear it.

**What we knew before the trial**
- `INFocusStatusCenter` is available from macOS 12. It only says whether a Focus is on, not which one.
- `isFocused` can be empty, for example when the user has not given permission.
- The likely requirement is the Communication Notifications entitlement. Discord and ChatGPT, both signed with a Developer ID, carry it together with an embedded provisioning profile. So it is possible outside the App Store.
- Developers report that macOS stops an app at launch if it has this entitlement without a matching profile, or if the profile names a different certificate.

**Step 1: a trial before any interface work.** Build a small test app with its own bundle ID, signed with the Developer ID. Check three cases: no entitlement, the entitlement with a profile, and permission refused. Record what `authorizationStatus` and `isFocused` return with a Focus on and off. The user approves the test App ID and the window first, then turns Focus on and off and answers the permission question.

**Result, 2026-12-25: it works, and the entitlement is required.** Tested on macOS 26 with a sandboxed app signed with the Developer ID.

| Case | Permission | What the app read |
|---|---|---|
| Entitlement and profile, before asking | not asked | off |
| Entitlement and profile, allowed | allowed | on within seconds of turning on Do Not Disturb, then off again |
| No entitlement, allowed | allowed | off, and macOS logged "without Communication Notifications entitlement tried to get Focus Status" |

- Only the Focus permission was needed. macOS refused the test app's notification permission, perhaps because it ran from a temporary folder, and the status was still right. Apple's documentation asks for both.
- `isFocused` was off, not empty, when the app had no access. So trust it only when `authorizationStatus` is authorized. Without the entitlement even that is not enough, so `verify.sh` must check that the entitlement is there.
- Xcode's export made the profile and enabled the capability for the App ID. The profile accepted the certificate that the release workflow uses, and lasts until 2044.
- Not tested: refusing the permission, a Focus other than Do Not Disturb, and a Focus that lists the app as allowed. Apple says the last one reads as off. Step 2 tests all three before the setting ships.

**Step 2, now that the trial has shown it works**
1. Done on 2026-12-26, with the user's approval: `io.github.obadasemary.sakina` is registered on team `KM569NM77P` with Communication Notifications. Its profile, "Mac Team Direct Provisioning Profile: io.github.obadasemary.sakina", expires on 2044-12-20 and accepts the certificate the release workflow uses.
2. Add the entitlement only when the build has the profile, so ad-hoc local builds still open. Release tags build without both until step 7 has passed, and the app shows the setting only when its own signature has the entitlement.
3. The profile is stored as the sixth secret, `PROVISIONING_PROFILE_BASE64`. The first trial showed that Xcode refuses this profile when signing is manual, because Xcode made it. So Xcode signs as before, and `add_focus.sh` adds the profile and the entitlement and signs the app again. Only a trial with `adhan_focus` on does this. Then `verify.sh` checks that the profile matches the app, the team and the certificate.
4. Put the decision in SakinaKit, with tests: setting off, not allowed, unknown, Focus on, Focus off. Unknown means the adhan plays, so a prayer is never silenced by mistake.
5. Read the status when the adhan is due, in `AdhanController.present`. During a Focus it becomes the silent alert that already exists: 30 seconds in the notch, no sound, and your music goes on. A Focus that starts during the adhan does not stop it.
6. Show the setting in the adhan section, off by default. Ask for permission only when it is turned on, and say so if it was refused.
7. Before the setting ships, test on a signed build: permission refused, permission turned off later in System Settings, another Focus such as Work, and a Focus that allows Sakina. In all of these except Work, the adhan must play.

**Step 7 for the user, about 10 minutes.** Use the DMG of a Release trial run with `adhan_focus` on. The line under the switch in Settings, Prayer says what the adhan would do and follows changes within a few seconds, so there is no need to wait for a prayer.

1. The coordinator quits the running Sakina. Open the DMG and drag Sakina to a folder other than Applications, then open it there. It must open.
2. Settings, Prayer: turn on "Quiet the adhan during macOS Focus" and answer Don't Allow. The line says Sakina isn't allowed to see your Focus, so the adhan plays.
3. Click Open System Settings and allow Sakina under Focus. The line goes back to the normal text.
4. Turn on Do Not Disturb, then Work. For each, the line says a Focus is on now. Turn them off, and the line goes back.
5. In System Settings, Focus, add Sakina to the allowed apps of Work, then turn on Work. The line must not say a Focus is on now.
6. Turn off Sakina under Privacy & Security, Focus. The line says Sakina isn't allowed again.
7. Once, with Do Not Disturb on, let a real prayer come: it shows in the notch without sound.

**If the trial fails:** leave the setting out of 1.0 and say so in the README. No private APIs and no reading of system Focus files.

**Risk:** a wrong profile makes the released app fail to open. Before publishing, open the signed build once on the user's Mac. When the certificate is renewed, before 2028-01-23, make a new profile that lists the new certificate and replace the secret.

## B. Arabic and English pass

**Where it stands:** done on 2026-12-27. Every string the app shows has English and Arabic, and the app offers only those two languages.

1. Done: `scripts/localization/check_arabic.py` lists strings whose Arabic is missing, unreviewed or the same as the English. The list is empty, so CI runs it with `--strict`. After the build, `check_catalog_keys.py` fails when the app uses a string the catalog does not have. Symbols are marked as not for translation, and names that stay the same go in `same_in_arabic.txt`.
2. Done: strings that skipped the catalog now go through it. These were the shelf menu and its dialogs, the welcome screens, the picker choices, the volume and brightness displays and the permission questions.
3. Done: strings and views left over from Boring Notch that nothing used are gone, and so are its 14 other languages.
4. Done: one Arabic style, simple standard Arabic, and one English spelling. Every string is in `docs/content-review/2026-12-interface.html` with the English and Arabic side by side, for the user to read.
5. Done off the screen: all Settings pages except About, the welcome screens, the closed notch displays and the empty player, right to left. Still to look at in the running app: the shelf menu and its dialogs, and the permission questions.
6. Known limit: the Settings window stays left to right when Sakina is in Arabic and the Mac is not.

Religious text is not part of this pass. It stays under its own review.

## C. Performance budget

**Measured on 2026-12-24**, on the user's Mac, with a phase 7 trial build, the notch closed and nothing playing, over 60 s: 0.05% CPU, 94 MB of memory including the media helper, and 7 wake-ups per second. This is one sample, to be repeated.

**Limits**, accepted as a start

| State | CPU, one core | Memory footprint |
|---|---|---|
| Idle, notch closed | 0.5% on average over 5 minutes | 120 MB |
| Music playing, notch closed | 3% | 150 MB |
| Quran radio playing, notch closed | 3% | 150 MB |
| Notch open on any page | 10% | 200 MB |
| After 8 hours of normal use | same as idle | no more than 20 MB above the start |

The DMG stays under 40 MB.

**Tasks**
1. Done: `scripts/performance/measure.py` watches a running Sakina and its helpers without changing them. Put Sakina in the state first, then run it with `idle`, `music`, `radio` or `open`. It takes a minute and prints CPU, memory, wake-ups and a pass or fail. For the idle limit add `--seconds 300`. For the 8-hour row, note the memory at the start, then run it later with `--start-memory`.
2. Done off the screen on 2026-12-27, before and after the changes. The results and what is left for the running app are in `docs/performance.md`.
3. Done: the open player was over the limit with a long title, and it redrew while paused. `AnimatedFace` was unused and is removed. The places looked at first were the music bars timer (every 0.3 s), the player's `TimelineView` (every 0.1 s while playing), the blinking face timer in `AnimatedFace` and the media helper process.
4. Measure again on the signed build before the release, and add the results to `docs/performance.md`.

This is measured by hand before each release. CI machines are too uneven for these limits.

## D. Homebrew cask

**The official Homebrew list is not open to Sakina yet.** When the owner submits their own app, Homebrew asks for 90 forks, 90 watchers or 225 stars. When someone else submits it, 30 forks, 30 watchers or 75 stars. Sakina has none today.

**Plan: our own tap**, a public repository `obadasemary/homebrew-sakina`:

```bash
brew install --cask obadasemary/sakina/sakina
```

1. Create the repository, once 0.1.0 is published.
2. Write the cask: the DMG address from the GitHub release, its checksum, macOS 14 or later, `auto_updates true` because Sakina updates itself, quit on uninstall, and `zap` for the app's container.
3. No step that removes the quarantine flag. Sakina is notarized, so it is not needed.
4. Test install, upgrade and uninstall on a separate macOS user account. Never on the user's running copy.
5. After each release, the workflow opens the cask update. This needs a token limited to the tap repository, added by the user as a secret.

This starts only after 0.1.0 is published, because the cask needs a real download.

## Before 1.0

- The user has checked points 4, 5 and 8 of the adhkar review against the printed Hisn al-Muslim.
- Phase 7's lock screen leak fix and the CGSSpace fix are merged.
- An update between two published versions has been tested from inside the app.
- The first open of the signed DMG has been checked on a separate macOS user account.

## Decisions, 2026-12-24

1. Focus: with the setting on, the adhan shows without sound. The setting is off by default.
2. Languages: Arabic and English only.
3. Homebrew: create `obadasemary/homebrew-sakina` after the first release is published.
4. The performance limits are a start, and can be tightened after the first full measurement.

Since then, the user approved publishing 0.1.0 and 0.1.1 on 2026-12-25, and registering the App ID on 2026-12-26. Each later release needs its own approval.

## Sources

- Focus status API: <https://developer.apple.com/documentation/intents/infocusstatuscenter>
- Homebrew's acceptance rules: <https://docs.brew.sh/Package-Acceptance-Policy>
- Cask format: <https://docs.brew.sh/Cask-Cookbook>
