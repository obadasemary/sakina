# Sakina phase 8: Release 1.0

Status: draft for the user's approval. No app code is written until the coordinator gives phase 8 its turn, after phase 7.

The signed release workflow and in-app updates are done (`docs/release.md`). Four pieces are left. A, B and C change app code, and D does not. Suggested order: A, C, B, then D. The language pass comes after the other code so it covers every new string.

## A. The adhan respects Focus

**Goal:** a setting "Quiet the adhan during Focus". When it is on and a Focus is active, the adhan shows in the notch without sound.

**What we know**
- `INFocusStatusCenter` is available from macOS 12. It only says whether a Focus is on, not which one.
- `isFocused` can be empty, for example when the user has not given permission.
- The likely requirement is the Communication Notifications entitlement. Discord and ChatGPT, both signed with a Developer ID, carry it together with an embedded provisioning profile. So it is possible outside the App Store.
- Developers report that macOS stops an app at launch if it has this entitlement without a matching profile, or if the profile names a different certificate.

**Step 1: a trial before any interface work.** Build a small test app with its own bundle ID, signed with the Developer ID. Check three cases: no entitlement, the entitlement with a profile, and permission refused. Record what `authorizationStatus` and `isFocused` return with a Focus on and off. The user turns Focus on and off and answers the permission question.

**Step 2, only if the trial works**
1. The user approves registering the App ID `io.github.obadasemary.sakina` with Communication Notifications, and a Developer ID provisioning profile for it.
2. Add the entitlement for release builds only, so ad-hoc local builds still open.
3. Give the release workflow the profile as a sixth secret. `build.sh` signs with it, and `verify.sh` checks that the profile matches the app, the team and the certificate.
4. Put the decision in SakinaKit, with tests: setting off, not allowed, unknown, Focus on, Focus off. Unknown means the adhan plays, so a prayer is never silenced by mistake.
5. Read the status when the adhan starts, in `AdhanController.beginAdhan`. A Focus that starts during the adhan does not stop it.
6. Show the setting in the adhan section, off by default. Ask for permission only when it is turned on, and say so if it was refused.

**If the trial fails:** leave the setting out of 1.0 and say so in the README. No private APIs and no reading of system Focus files.

**Risk:** a wrong profile makes the released app fail to open. Before publishing, open the signed build once on the user's Mac.

## B. Arabic and English pass

**Where it stands:** `Localizable.xcstrings` has 371 strings. Of the 357 in use, 138 are translated to Arabic, and 213 are still English text marked "needs review". Some of those are only symbols or numbers.

**Tasks**
1. Add a check to CI that lists strings whose Arabic is missing, unreviewed or the same as the English. Names such as Spotify, and symbols, go on a short allow list. It reports at first, and fails the build once the list is empty.
2. Remove the 14 strings no longer used, and mark symbol-only strings as not for translation.
3. Translate the rest in groups: Settings, onboarding, music, calendar, shelf, system displays. The user reviews one page with the English and Arabic side by side.
4. Review the English too: one style, and no leftover Boring Notch names outside the credits.
5. Check every screen in both languages, right to left in Arabic: the notch, all Settings pages, onboarding, menus and permission questions.
6. The Settings window stays left to right when Sakina is in Arabic and the Mac is not. Fix it or keep it listed as a known limit.
7. Decide on the 14 other languages from Boring Notch (question 2).

Religious text is not part of this pass. It stays under its own review.

## C. Performance budget

**Measured on 2026-12-24**, on the user's Mac, build 271, notch closed and nothing playing: 0.03 s of CPU in 60 s, and an 87 MB memory footprint. This is one sample, to be repeated.

**Proposed limits**

| State | CPU, one core | Memory footprint |
|---|---|---|
| Idle, notch closed | 0.5% on average over 5 minutes | 120 MB |
| Music playing, notch closed | 3% | 150 MB |
| Quran radio playing, notch closed | 3% | 150 MB |
| Notch open on any page | 10% | 200 MB |
| After 8 hours of normal use | same as idle | no more than 20 MB above the start |

The DMG stays under 40 MB.

**Tasks**
1. Add `scripts/performance/measure.sh`. It samples a running Sakina for a minute and prints CPU, memory, wake-ups and a pass or fail for the chosen state. The 5-minute and 8-hour rows are longer runs of the same script.
2. Measure each state on the release build, before changing anything.
3. Fix only what is over the limit. First places to look: the music bars timer (every 0.3 s), the player's `TimelineView` (every 0.1 s while playing), the blinking face timer in `AnimatedFace`, which is never stopped, and the media helper process.
4. Measure again and keep the results in `docs/performance.md`.

This is measured by hand before each release. CI machines are too uneven for these limits.

## D. Homebrew cask

**The official Homebrew list is not open to Sakina yet.** When the owner submits their own app, Homebrew asks for 90 forks, 90 watchers or 225 stars. When someone else submits it, 30 forks, 30 watchers or 75 stars. Sakina has none today.

**Plan: our own tap**, a public repository `obadasemary/homebrew-sakina`:

```bash
brew install --cask obadasemary/sakina/sakina
```

1. The user approves creating the repository.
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

## Questions for the user

1. Focus: is showing the adhan without sound the right behaviour, with the setting off by default? Recommended: yes.
2. Other languages: keep the 14 partial ones from Boring Notch, or ship Arabic and English only? Recommended: Arabic and English only, because the prayer and worship screens are not translated in the others.
3. Homebrew: create `obadasemary/homebrew-sakina` after the first release? Recommended: yes.
4. Are the performance limits acceptable as a start? They can be tightened after the first full measurement.

## Sources

- Focus status API: <https://developer.apple.com/documentation/intents/infocusstatuscenter>
- Homebrew's acceptance rules: <https://docs.brew.sh/Package-Acceptance-Policy>
- Cask format: <https://docs.brew.sh/Cask-Cookbook>
