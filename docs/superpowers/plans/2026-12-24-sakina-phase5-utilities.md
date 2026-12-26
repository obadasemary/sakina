# Sakina Phase 5: Utilities Implementation Plan

Status: approved by the user on 2026-12-24. On 2026-12-25 the coordinator started the parts that only add files to `SakinaKit`: Tasks 2, 3 and 4, and Part A of Tasks 8 to 11. Those parts are done. The plan was checked against `main` (`3d97f98`) on 2026-12-26. The app tasks start when the coordinator gives the turn, after phase 4e, and do not wait for the user's trial.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a Tools tab with a private clipboard history that cleans links, a system monitor, keep awake and one-tap shortcuts, plus one Settings page for alerts.

**Architecture:** Every rule lives in `SakinaKit` behind small protocols, so `swift test` covers it without touching the real clipboard. The app side is thin SwiftUI in `boringNotch/Sakina/Tools/`, with one controller per feature that owns its timer. Closed-notch alerts are posted to phase 4's `NotchSlotController` and nowhere else.

**Tech Stack:** Swift 6, SwiftUI, AppKit, IOKit, Defaults, macOS 14+, Xcode 26.3, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-24-sakina-phase5-utilities-design.md`
**Mockup (approved):** `docs/superpowers/mockups/2026-12-24-phase5-utilities.html`
**Arbiter:** `docs/superpowers/specs/2026-12-24-sakina-notch-slot-design.md` (phase 4, `ce2c1fc`)

## Two pull requests

- **5a, tasks 1 to 7:** the Tools tab with the clipboard page, link cleaning, Settings → Tools and Settings → Alerts.
- **5b, tasks 8 to 13:** system monitor, keep awake, shortcuts, battery and AirDrop alerts.

Each leaves a working app. While only one page exists the side icons are hidden.

## What main changed

Checked at `3d97f98`, after the radio (#11), Restart to Update (#10) and the Today tab (#17 to #19). Where a task below disagrees with this section, this section wins. Look again once 4e is merged.

- **Rail:** `boringNotch/Sakina/PageRail.swift` already is the shared rail (32 × 26). `ToolsPage` adopts `RailPage` (`title`, `icon`). There is no `SideRail`, and the Prayer and Today tabs are not touched. `PageRail` shows every case, so `ToolsPage` gets `system` in Task 8 and `shortcuts` in Task 9, and 5a leaves the rail out.
- **Per-notch state:** `ToolsNotchState` is made in `WorshipNotchState.Scope`, beside `DayNotchState`. That modifier already sees every opening and closing.
- **Observing:** `boringNotch/Sakina/Observing.swift` has `NotificationCenter.observe(_:for:perform:)`. Lock comes from `ScreenLock.shared.onChange`, not from our own observer.
- **Notices:** identifiers and requests live in the kit, as in `DayActivities.swift`. Ours go in the new `Packages/SakinaKit/Sources/SakinaKit/Notch/ToolsActivities.swift` with `ToolsActivitiesTests.swift`. Contents are registered in `NotchActivities.start()`, which also starts the controllers, as it does for the planner. `PrayerServices.start()` stays as it is.
- **Settings:** the sidebar now ends its Sakina part with Prayer, Worship, "Quran", "Today". "Tools" and "Alerts" follow "Today", as a link and a case each. `SettingsNavigation` gets `showToolsSettings()`.
- **Defaults:** all of Sakina's keys are in `Settings/SakinaDefaults.swift`, so ours go there and `ToolsDefaults.swift` is not made. Kit types get `@retroactive Defaults.Serializable`.
- **Icon:** 4e gives the Overview page `square.grid.2x2.fill`, so the Tools tab uses `wrench.and.screwdriver.fill`.
- **Strings already in the catalog:** `System`, `Shortcuts` and `Battery` are upstream's, with untranslated Arabic, and are used elsewhere. Ours have their own keys: `tools.system`, `tools.shortcuts`, `tools.battery`. `Pause`, `Resume`, `Add`, `1 hour`, `%@ of %@` and `Remove` ("إزالة") are reused as they are. Phase 4e adds to the same file: add our strings by key and never rewrite the file.
- **Radio and lyrics:** the radio posts as `music` (`nowPlaying`), so it hides the cup as the spec says. `Restart to Update` quits the app, which erases the history, as the page says.
- **`ContentView`:** one case, `case .tools: ToolsTabView(onScrollAreaHover: { vm.isHoveringCalendar = $0 })`.
- **4e, checked at `66e21be`:** it added strings and moved `dayPage` to a new key. Nothing here changes. `ScrollArea` got a `background`, black by default.
- **Nothing changed** in the shelf's sharing code, `BatteryStatusViewModel` or the entitlements.

## What waits for the user

Built and checked without them, off or marked as untried, and listed in `autonomy.md`:

- The clipboard trial (Task 1 steps 2 to 4). Until then history and cleaning are off by default, and only the known types are read.
- A real shortcut run (Task 1 step 1) and AirDrop to a phone (Task 12 step 4). `alertAirDropSent` is off by default until it was seen working.
- Task 7 step 7.

## Global Constraints

- App code starts only on the coordinator's word, after phase 4e. The kit parts named in the status line start on 2026-12-25: new files only, `swift test` only, no `xcodebuild`, no persistent store. Before the app code, first rebase the unpushed branch on `origin/main`, then compare every path, name and signature here with the code. Correct the plan in its own commit before Task 1.
- Clipboard content never reaches a file, Defaults, a log, a crash message or the network. No `print`, `NSLog` or `Logger` in `SakinaKit/Clipboard` or `boringNotch/Sakina/Tools`. Clipboard types have no `Codable` and no custom `description`.
- Tests and harnesses never read or write the general clipboard. They use a fake or `NSPasteboard(name:)` with a unique name. Task 1 is the one exception, with the user present.
- Fail closed. A copy is read only when every one of its type names is known, it holds exactly one item, and the app in front is known. Anything else is not read, recorded or cleaned. The trial in Task 1 may widen the lists in `ClipboardFilter`, and nothing else does.
- History and cleaning are off until the user turns them on, and stay off by default until the user has done the trial. With both off there is no clipboard timer. With the monitor page closed there is no sampling.
- No new entitlement, no new permission, no network request, no new package.
- The notch never takes the keyboard. No auto-paste.
- `en` and `ar` values for every string in `boringNotch/Localizable.xcstrings`. The app uses formal Arabic, so the table below replaces the mockup's wording. In Arabic no middle dot stands beside a digit.
- Colors come from `Color.prayer…`, digits from `PrayerTimeText`. Clipboard text keeps its own digits and its own direction (`TextDirection.firstStrong`).
- Files in `boringNotch/Sakina` join the target by themselves. The unused `Clipboard+Content.swift` and `clipboardHistoryPanel` stay untouched.
- No explanatory comments. Commit subjects under 72 characters, a blank line, then a body with what and why.
- Package tests: `/usr/bin/xcrun --toolchain XcodeDefault swift test --package-path Packages/SakinaKit`, because `swift` on this Mac's PATH is an old toolchain. If the module `Spatial` cannot be built, use an own `CLANG_MODULE_CACHE_PATH` and `--scratch-path`. App build: `xcodebuild -project boringNotch.xcodeproj -scheme boringNotch -configuration Debug -destination 'platform=macOS' -derivedDataPath build/dd CODE_SIGNING_ALLOWED=NO build`, expecting `** BUILD SUCCEEDED **`. 20 GiB free first, one build at a time across sessions.
- Views are checked by rendering the real view off screen at 640 × 190, in Arabic and English, against the mockup. The harness is never committed and never opens a visible window. The user's running Sakina is never touched.

## Exact copy

The mockup's Arabic is colloquial, and the released app is formal, so its buttons and labels change as follows. `/` separates strings that are stored apart. Counts use plural variations in the catalog. Adhan and dhikr reminder reuse their existing strings.

| English | Arabic |
|---|---|
| Tools | الأدوات |
| Clipboard | الحافظة |
| System | الجهاز |
| Shortcuts | الاختصارات |
| Clipboard history | سجل الحافظة |
| Kept in this Mac's memory only, gone when Sakina quits | تُحفظ في ذاكرة هذا الماك فقط، وتُمحى عند إغلاق سكينة |
| Skips passwords that their apps mark as private | تتجاوز كلمات المرور التي تعلّمها تطبيقاتها بأنها خاصة |
| Removes tracking from links, with no internet use | تزيل التتبع من الروابط دون استخدام الإنترنت |
| Turn on | تشغيل |
| Turn on history | تشغيل السجل |
| macOS will ask before Sakina reads what you copy. Choose Always Allow. | سيسألك macOS قبل أن تقرأ سكينة ما تنسخه. اختر السماح دائمًا. |
| macOS is blocking Sakina from reading what you copy. | يمنع macOS سكينة من قراءة ما تنسخه. |
| Open System Settings | فتح إعدادات النظام |
| Click to show what you copied | اضغط لعرض ما نسخته |
| %@ items, in memory only | %@ عناصر، في الذاكرة فقط |
| Nothing copied yet | لم تنسخ شيئًا بعد |
| Paused. New copies aren't recorded. | متوقف مؤقتًا. لا يُسجَّل ما تنسخه الآن. |
| Pause / Resume | إيقاف مؤقت / استئناف |
| Clear all | مسح الكل |
| Copied | تم النسخ |
| Image %@ × %@ | صورة %@ × %@ |
| cleaned | منظّف |
| Copy original link | نسخ الرابط الأصلي |
| Remove | حذف |
| Undo | تراجع |
| Link cleaned | تم تنظيف الرابط |
| %@ trackers | %@ متتبعات |
| CPU / Memory / Network / Battery | المعالج / الذاكرة / الشبكة / البطارية |
| %@ of %@ | %@ من %@ |
| Pressure: normal / high / critical | الضغط: عادي / مرتفع / حرج |
| %@ cycles | %@ دورة |
| Plugged in / On battery | موصول بالشاحن / على البطارية |
| Keep awake | منع النوم |
| Mac stays awake | الماك مستيقظ |
| %@ left | متبقٍ %@ |
| 30 min / 1 h / 2 h / Until I stop it | ٣٠ دقيقة / ساعة / ساعتان / حتى أوقفه |
| The screen stays on too, which uses more battery. | تبقى الشاشة مضاءة أيضًا، وهذا يستهلك البطارية. |
| Battery is under 20% | البطارية أقل من ٢٠٪ |
| Keep awake ended | انتهى منع النوم |
| Add | إضافة |
| Add shortcut | إضافة اختصار |
| Shortcut / App / Link | اختصار / تطبيق / رابط |
| Couldn't run | تعذّر التشغيل |
| No longer exists | لم يعد موجودًا |
| Clean links | تنظيف الروابط |
| Replaces the copied link with one without utm, fbclid and similar. | تستبدل الرابط المنسوخ بنسخة دون utm وfbclid وما يشبههما. |
| Remember for | مدة الحفظ |
| 1 hour / 1 day / Until Sakina quits | ساعة / يوم / حتى إغلاق سكينة |
| Never record from | لا تسجّل من |
| Skip what looks secret | تجاوز ما يبدو سريًا |
| Card numbers and secret keys. No app can recognise every password. | أرقام البطاقات والمفاتيح السرية. لا يستطيع أي تطبيق التعرف على كل كلمات المرور. |
| Clear history now | مسح السجل الآن |
| Alerts | التنبيهات |
| Each prayer has its own setting. | لكل صلاة إعدادها. |
| Charger | الشاحن |
| Connected or disconnected, and Low Power Mode. | عند التوصيل أو الفصل، ونمط الطاقة المنخفضة. |
| Low battery | البطارية منخفضة |
| At 20% and 10%. | عند ٢٠٪ و١٠٪. |
| Fully charged | اكتمل الشحن |
| When a file from the shelf finishes sending. | عند انتهاء إرسال ملف من الرف. |
| Sent | تم الإرسال |
| Cleaned links | الروابط المنظّفة |

## Review Focus

1. **A signed link**, such as a private download with `X-Amz-Signature`. Removing any parameter breaks it, so it is left alone. Pinned in Task 2.
2. **Copy in a password app, then switch away within the same second.** Still not recorded. Pinned in Task 3.
3. **Copying a file in Finder.** The clipboard also carries its name as text. Nothing is recorded. Pinned in Task 3.
4. **The Mac sleeps past the end of keep awake.** On wake it is off, and the end is announced once. Pinned in Task 9.
5. **A shortcut that runs for minutes.** A second click does not start it again, and the notch stays usable. Pinned in Task 10.

## Files

| File | Responsibility |
|---|---|
| `Packages/SakinaKit/Sources/SakinaKit/Clipboard/LinkCleaner.swift` | Which parameters go, and nothing else |
| `…/Clipboard/ClipboardFilter.swift`, `FrontApps.swift`, `SecretDetector.swift`, `HTMLText.swift` | What may be read and recorded |
| `…/Clipboard/ClipboardHistory.swift` | Limits, order, expiry |
| `…/Clipboard/ClipboardRecorder.swift` | One check, from change to outcome, and copying back |
| `…/System/SystemSample.swift`, `SystemReader.swift` | Monitor arithmetic, kernel readings |
| `…/System/KeepAwakeSession.swift`, `BatteryAlerts.swift` | When keep awake ends, when a battery alert is due |
| `…/Shortcuts/ShortcutTiles.swift` | Tile list rules, parsing the shortcut list |
| `boringNotch/Sakina/Tools/` | Tab, pages, controllers, notices, Settings pages |

---

### Task 1: Settle the open questions, with the user

**Now, without the user:** step 5 on public links, step 6, and from step 1 only this: a signed, sandboxed, hardened test app runs `shortcuts list` and runs an identifier that does not exist. An exit code from `shortcuts` itself shows that it can be reached; a sandbox error moves Task 10 to the XPC helper. The rest waits for the user and blocks no task.

**Results, 2026-12-26** (in the spec, "Checked before building"): all per-site rules stay, tabs are 34 pt, and `shortcuts` runs from the sandbox without the helper.

**With the user:** the user is asked for fifteen minutes first, because this uses their clipboard and one test shortcut. Nothing they copied themselves is read: they are told that the clipboard will be overwritten.

**Files:**
- Modify: the spec (a new section, "Checked before building"), and this plan where a finding changes it

**Interfaces:**
- Produces: the final allowed-type list for Task 3, the final per-site list for Task 2, the way to run a shortcut for Task 10, and the tab width for Task 6.

- [ ] **Step 1: Shortcut run.** The user makes a shortcut named "Sakina Test" with one Text action. A throwaway app, sandboxed and signed with the hardened runtime (`codesign -o runtime`), opened with `open`, runs `/usr/bin/shortcuts run <identifier>` and `/usr/bin/shortcuts list --show-identifiers`, and opens an app and a web link with `NSWorkspace`. Expected: exit code 0, and no dialog. If `run` fails, Task 10 uses the XPC helper; if that fails too, `shortcuts://run-shortcut?name=`.
- [ ] **Step 2: Browser types.** On a local test page the user copies, in Safari, Chrome and Firefox: the address bar, a link's address, and an image. A script records type names, and content only when it equals the test page's own link. Expected: a table in the spec. Correct `knownTypes`, `allowedLinkTypes` and the text-or-image rule in Task 3 if it disagrees.
- [ ] **Step 3: Password apps.** With a dummy entry the user makes, copy its password from Passwords, from the Passwords menu bar item, from Safari's AutoFill settings, from Bitwarden, and from a browser's password extension. Record type names and the app in front, never content. Expected: a table in the spec saying which are caught by a marker, which only by the app in front, and which by neither. If Passwords is caught by neither, stop and tell the user before any clipboard code. `com.apple.Passwords`, `com.apple.keychainaccess` and `com.bitwarden.desktop` were read from the installed apps. The two 1Password identifiers are from memory, because it is not installed here: confirm them from its own documentation or leave them out, since its marker already covers it.
- [ ] **Step 4: The paste permission.** `defaults write <throwaway id> EnablePasteboardPrivacyDeveloperPreview -bool yes` made a test app report `.default` on macOS 26.7.3, so the "ask" state can be tried here. With the user answering the dialogs, find whether reading type names or `org.nspasteboard.source` asks, and what a read returns after "Don't Allow". If type names ask, the first-time page must say so before "Turn on". Never set this key for Sakina itself or globally.
- [x] **Step 5: Per-site rules.** For five public links each of YouTube, Spotify, Instagram and X, open the link with and without the parameters. Expected: the same page. A rule that fails is removed from Task 2.
- [x] **Step 6: Tab width.** Render the header off screen with five tabs, in both languages, for the narrowest notched screen. Record the largest width that fits. Expected: 34 pt or more. If less, stop and ask the coordinator, because phase 6 adds a tab too.
- [ ] **Step 7: Remove** the throwaway app and its container and defaults. Commit "Record what was checked before phase 5".

### Task 2: Link cleaning

**Files:**
- Create: `Packages/SakinaKit/Sources/SakinaKit/Clipboard/LinkCleaner.swift`
- Test: `Packages/SakinaKit/Tests/SakinaKitTests/LinkCleanerTests.swift`

**Interfaces:**
- Produces:
```swift
public struct CleanedLink: Equatable, Sendable {
    public let link: String
    public let original: String
    public let removedCount: Int
}
public enum LinkCleaner {
    public static let trackingNames: [String]
    public static func isLink(_ text: String) -> Bool          // the whole trimmed text is one http(s) link
    public static func clean(_ text: String) -> CleanedLink?   // nil: not a link, or nothing to remove
}
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test(arguments: [
    ("https://a.com/p?utm_source=x&id=4&fbclid=9", "https://a.com/p?id=4", 2),
    ("https://a.com/p?utm_source=x", "https://a.com/p", 1),
    ("https://a.com/p?UTM_Source=x&b=%D8%B3+1&b=#s?utm_x=1", "https://a.com/p?b=%D8%B3+1&b=#s?utm_x=1", 1),
    ("https://youtu.be/abc?si=Q1&t=42", "https://youtu.be/abc?t=42", 1),
    ("https://www.youtube.com/watch?v=abc&feature=share", "https://www.youtube.com/watch?v=abc", 1),
    ("https://open.spotify.com/track/1?si=Q1", "https://open.spotify.com/track/1", 1),
    ("https://www.instagram.com/p/1/?igsh=Q1", "https://www.instagram.com/p/1/", 1),
    ("https://x.com/a/status/1?s=20&t=Q1", "https://x.com/a/status/1", 2),
    ("  https://a.com/?gclid=1\n", "https://a.com/", 1),
])
func removesTrackingOnly(link: String, clean: String, removed: Int)

@Test(arguments: [
    "https://a.com/p?id=4", "https://a.com/?si=1", "https://notyoutube.com/?si=1", "https://x.com/search?q=a&t=1",
    "https://www.amazon.com/dp/1?tag=shop-20", "see https://a.com/?utm_source=x", "ftp://a.com/?utm_source=x",
    "https://a.com/?utm_source=x https://b.com", "mailto:a@b.com?utm_source=x", "",
    "https://b.s3.amazonaws.com/f?utm_source=x&X-Amz-Signature=1", "https://a.com/f?sig=1&utm_source=x",
])
func leavesTheRestAlone(text: String)                     // clean(text) == nil

@Test(arguments: LinkCleaner.trackingNames)
func removesEveryListedName(name: String)
```
- [ ] **Step 2: Run** `swift test --package-path Packages/SakinaKit --filter LinkCleanerTests`. Expected: FAIL, `LinkCleaner` not found.
- [ ] **Step 3: Implement.** Split the raw string at the first `#`, then the first `?`, then `&`. Never rebuild it with `URLComponents`, which re-encodes. Names compare in lower case. `trackingNames` holds the spec's "any site" list, with `utm_` as a prefix rule beside it. A site matches its host or a subdomain of it: `youtube.com`, `youtu.be`, `spotify.com`, `instagram.com`, and `x.com` or `twitter.com` when the path contains `/status/`. A query with `signature`, `x-amz-signature`, `x-goog-signature`, `sig` or `hmac`, or with any name that contains `signature`, is left alone. So is a link with a backslash before its query, which browsers read as `/`, and one where a parameter to remove contains `;`, which some servers split on. `original` is the trimmed text. A link has the scheme `http` or `https` in any case, a host, and no white space inside. It is at most 8,192 UTF-8 bytes long, checked before anything else: comparing names full of combining marks takes quadratic time, and a longer one is simply text. The host is read without user info and port, in lower case. When no parameter is left, the `?` goes too. The per-site rules are provisional until Task 1 step 5 checks them on real links.
- [ ] **Step 4: Run the tests.** Expected: PASS.
- [ ] **Step 5: Commit** "Add link cleaning rules".

### Task 3: What may be recorded

**Files:**
- Create: `…/Clipboard/ClipboardFilter.swift`, `FrontApps.swift`, `SecretDetector.swift`, `HTMLText.swift`
- Test: `FrontAppsTests.swift`, `ClipboardFilterTests.swift`, `SecretDetectorTests.swift`

**Interfaces:**
- Produces:
```swift
@MainActor public protocol ClipboardAccess: AnyObject {
    var changeCount: Int { get }
    var itemCount: Int { get }
    var typeNames: Set<String> { get }                     // the never-read names alone if any, else the items' own; reads no content
    func string(forType name: String) -> String?
    func data(forType name: String) -> Data?
    func write(_ content: ClipboardContent) -> ClipboardWrite   // clears, then writes
    func clear() -> Int
}
public struct ClipboardWrite: Equatable, Sendable {
    public let changeCount: Int                            // the count of this very change
    public let isDone: Bool                                // false: the clipboard was cleared and nothing was written
}
public enum ClipboardContent: Equatable, Sendable {
    case text(String)
    case link(String, title: String?)
    case image(Data, typeName: String)                     // public.png or public.tiff
}
public struct ClipboardFilter: Equatable, Sendable {
    public var neverRecord: Set<String>                    // bundle identifiers
    public var skipsSecrets: Bool
    public init(neverRecord: Set<String> = defaultNeverRecord, skipsSecrets: Bool = true)
    public static let neverReadTypes: Set<String>          // the ten names in the first test below
    public static let knownTypes: Set<String>              // anything outside it means: do not read
    public static let allowedLinkTypes: Set<String>        // a subset of knownTypes
    public static let defaultNeverRecord: Set<String>      // com.apple.Passwords, com.apple.Passwords.MenuBarExtra,
                                                           // com.apple.systempreferences, com.apple.keychainaccess,
                                                           // com.1password.1password, com.agilebits.onepassword7, com.bitwarden.desktop
    @MainActor public func content(of clipboard: any ClipboardAccess, appsInFront: Set<String>) -> ClipboardContent?
    @MainActor public func canReplaceLink(on clipboard: any ClipboardAccess) -> Bool
}
public enum SecretDetector { public static func looksSecret(_ text: String) -> Bool }
public struct FrontApps: Equatable, Sendable {            // which apps were in front between two checks
    public init(current: String?)
    public mutating func activated(_ bundleIdentifier: String?)
    public mutating func takeSinceLastCheck() -> Set<String>      // the current app stays for the next one
}
enum HTMLText { static func visibleText(in html: String) -> String? }   // nil when it holds an image
```

- [ ] **Step 1: Write the failing tests** with a `FakeClipboard` that records every type it is asked to read.

```swift
@Test(arguments: ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType",
    "org.nspasteboard.AutoGeneratedType", "com.agilebits.onepassword", "de.petermaurer.TransientPasteboardType",
    "com.typeit4me.clipping", "Pasteboard generator type", "net.antelle.keeweb",
    "com.apple.is-remote-clipboard", "public.file-url"])
func aMarkedCopyIsNeverRead(marker: String)                // content == nil, clipboard.reads.isEmpty
@Test(arguments: ["dyn.ah62d4rv4gu8yc6durvwwaznwmuuha2pxsvw0e55bsmwca7d3sbwu", "com.example.unknown"])
func aCopyWithAnUnknownTypeIsNeverRead(type: String)       // beside plain text; reads.isEmpty
@Test func aCopyWhileTheAppInFrontIsUnknownIsNeverRead()   // appsInFront is empty; reads.isEmpty
@Test func aCopyOfSeveralItemsIsNeverRead()                // also zero items
@Test func noMarkerIsEverAKnownType()                      // neverReadTypes and knownTypes share nothing
@Test func bundleIdentifiersCompareWithoutCase()
@Test func aCopyWhileAPasswordAppWasInFrontIsNeverRead()   // reads.isEmpty
@Test func anAppLeftWithinTheSameSecondStillCounts()       // Passwords, then Safari: both are in the set
@Test func theAppInFrontCountsInEveryCheck()
@Test func aCopyWhoseSourceIsAPasswordAppIsNotRecorded()   // reads == ["org.nspasteboard.source"]
@Test func plainTextIsRecordedWithoutItsFormatting()       // rtf + text gives .text
@Test func aWholeLinkIsALinkAndKeepsItsTitle()
@Test func aLinkWithoutPlainTextIsReadFromItsURL()         // only public.url
@Test func textWinsOverAnImage()                           // spreadsheet cells
@Test func aCopiedImageWhoseTextIsItsAddressIsAnImage()
@Test func textOver200KBAndImagesOver10MBAreSkipped()
@Test func blankTextIsSkipped()
@Test func aLinkWithBrowserExtrasCanBeReplaced()           // url, text, title, HTML showing the same link or title
@Test func aLinkInsideRealRichTextCannotBeReplaced()       // other HTML text, an image, two items, an unknown type

@Test(arguments: ["4111 1111 1111 1111", "4111-1111-1111-1111"]) func findsCardNumbers(text: String)
@Test func findsPrivateKeysAndKeyPrefixes()
@Test(arguments: ["4111 1111 1111 1112", "+20 100 123 4567", "sketch", "ghp notes", "الاجتماع الساعة ٤"])
func ordinaryTextIsNotSecret(text: String)
```
- [ ] **Step 2: Run (FAIL).**
- [ ] **Step 3: Implement** `content` in this order. The first four checks read nothing.
  1. Any name in `neverReadTypes`: `nil`.
  2. Any name outside `knownTypes`, or no names: `nil`.
  3. `itemCount` is not 1: `nil`.
  4. `appsInFront` is empty, or holds a `neverRecord` identifier: `nil`.
  5. `org.nspasteboard.source`, when present, is read and names a `neverRecord` app: `nil`.
  6. The content: the first plain text type present, in the order below. Without one, `public.url` if it is a link. An image type together with no text, blank text or text that is a whole link (`LinkCleaner.isLink`) gives the image, PNG before TIFF. Otherwise the text wins: `.link` with its title from `public.url-name` (`nil` when blank or equal to the link), or `.text` unchanged. A link is stored trimmed. Blank text is `nil`.
  7. Over 200,000 UTF-8 bytes of text or 10,000,000 bytes of image: `nil`. The other content is not tried instead.
  8. `skipsSecrets` is on and the text or link looks secret: `nil`.

  `knownTypes`: plain text `public.utf8-plain-text`, `public.utf16-plain-text`, `public.utf16-external-plain-text`, `NSStringPboardType`; links `public.url`, `public.url-name`, `Apple URL pasteboard type`, `WebURLsWithTitlesPboardType`, `org.chromium.source-url`; rich text `public.html`, `public.rtf`, `com.apple.flat-rtfd`, `com.apple.webarchive`; tables `public.utf8-tab-separated-values-text`; images `public.png`, `public.tiff`; and `org.nspasteboard.source`. `allowedLinkTypes`: the plain text and link names, `public.html` and `org.nspasteboard.source`. Both are provisional until Task 1.

  `canReplaceLink` is true when there is one item, every name is in `allowedLinkTypes`, the text is a whole link, `public.url` is absent or the same link, and `public.html` is absent or its visible text is the link or its title. Text is compared trimmed. A name outside the list gives `false` without a read.

  `SecretDetector`: 13 to 19 digits in any script with optional white space or dashes, whole text, Luhn; any `-----BEGIN … PRIVATE KEY-----` or `… PRIVATE KEY BLOCK-----`; a first word of 20 characters or longer that starts with `sk-`, `sk_live_`, `rk_live_`, `ghp_`, `gho_`, `github_pat_`, `glpat-`, `xoxb-`, `xoxp-`, `AKIA`, `AIza` or `npm_`; on any line, after `=` or `:`, optional spaces and an optional quote, the same prefixes with 20 letters, digits, `-` or `_`, but not inside a link. Only keys are looked for after a name, since a time stamp can pass the card check. Test values are joined from two pieces, so that GitHub's own scanner does not flag the repository. `HTMLText` strips tags and entities by hand: `NSAttributedString(html:)` can load remote content. Invisible format characters are dropped before these checks, and every check takes linear time, because any page can put 200 KB on the clipboard. The size of the text is checked before anything else looks at it, and HTML over the same limit gives `false`. `visibleText` is `nil` for embedded media too. It drops `script`, `style`, `head` and comments, decodes the common named and the numeric entities, and collapses white space.
- [ ] **Step 4: Run (PASS). Step 5: Commit** "Decide what the clipboard may record".

### Task 4: History and recorder

**Files:**
- Create: `…/Clipboard/ClipboardHistory.swift`, `ClipboardRecorder.swift`
- Test: `ClipboardHistoryTests.swift`, `ClipboardRecorderTests.swift`

**Interfaces:**
- Consumes: Tasks 2 and 3.
- Produces:
```swift
public struct ClipboardItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let content: ClipboardContent
    public let originalLink: String?                       // set when cleaned
    public let appName: String?
    public let copiedAt: Date
}
public enum ClipboardLifetime: String, CaseIterable, Sendable { case hour, day, untilQuit }
public struct ClipboardHistory: Equatable, Sendable {      // 20 items, 50 MB of images
    public private(set) var items: [ClipboardItem]         // newest first
    public mutating func add(_ item: ClipboardItem)
    public mutating func remove(_ id: UUID)
    public mutating func removeAll()
    public mutating func removeExpired(at now: Date, lifetime: ClipboardLifetime)
    public func nextExpiry(lifetime: ClipboardLifetime) -> Date?
}
public struct ClipboardOptions: Equatable, Sendable {
    public var recordsHistory, cleansLinks: Bool
    public var filter: ClipboardFilter
    public init(recordsHistory: Bool = false, cleansLinks: Bool = false, filter: ClipboardFilter = ClipboardFilter())
}
@MainActor @Observable public final class ClipboardRecorder {
    public init(clipboard: any ClipboardAccess)
    public private(set) var history: ClipboardHistory
    public private(set) var lastCleaned: CleanedLink?
    public func skipCurrentCopy()                          // on start, resume, wake and unlock
    @discardableResult
    public func check(_ options: ClipboardOptions, appsInFront: Set<String>, appName: String?, now: Date) -> CleanedLink?
    @discardableResult public func copy(_ id: UUID) -> Bool             // false: nothing was written
    @discardableResult public func copyOriginalLink(of id: UUID) -> Bool
    public func undoLastCleaning()
    public func remove(_ id: UUID)
    public func removeExpired(at now: Date, lifetime: ClipboardLifetime)
    public func nextExpiry(lifetime: ClipboardLifetime) -> Date?        // items and the last cleaned link
    public func eraseHistory()                             // history turned off: items only
    public func forgetLastCleaning()                       // cleaning turned off
    public func clearAll()
}
```

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func keepsTheNewestTwenty()
@Test func copyingTheSameThingMovesItToTheFront()
@Test func imagesStayUnderFiftyMegabytesByDroppingTheOldestImages()     // text items stay
@Test(arguments: [(ClipboardLifetime.hour, 3600.0), (.day, 86400)]) func expiresOnTime(…)
@Test func untilQuitNeverExpires()

@Test func nothingIsReadWhenTheCountHasNotChanged()
@Test func whatWasOnTheClipboardBeforeTurningOnIsNotRecorded()
@Test func bothAreOffByDefault()                                        // ClipboardOptions(); a check then reads nothing
@Test func aSkippedCopyIsNeverPickedUpLater()                           // password app in front, then the same count with Safari in front
@Test func aCopyMadeWhileBothAreOffIsNeverPickedUpLater()
@Test func aCopyThatChangesWhileBeingReadIsDropped()                    // not recorded; the new count is looked at by the next check
@Test func aLinkThatCannotBeReplacedIsRecordedAsItIs()
@Test func aTrackedLinkIsReplacedAndItsOriginalKept()
@Test func aNewCopyDuringCleaningIsNotOverwritten()                     // the fake changes on read; no write happens
@Test func sakinasOwnWritesAreNotRecordedAgain()                        // clean, copy(id), undo
@Test func copyingTheOriginalLinkIsNotCleanedAgain()
@Test func cleaningAloneKeepsNoHistoryButOneOriginal()
@Test func historyAloneChangesNothingOnTheClipboard()
@Test func aSecretIsNeitherRecordedNorCleaned()
@Test func clearAllEmptiesTheClipboardOnlyIfItHoldsAHistoryItem()
@Test func clearAllForgetsTheLastOriginalLink()
```
- [ ] **Step 2: Run (FAIL). Step 3: Implement.** The recorder remembers the last `changeCount` it saw, from `init` on, and stores a new one before any other check, so that a copy skipped for any reason is never looked at again. It compares the count again after reading, because the content may belong to a newer copy: if it changed, the read content is dropped and nothing is written. It stores the count after its own writes, failed ones too. After a failed cleaning it writes the original once, unless there is a newer copy, and records the original. A failed Undo can be tried again. A replaced link keeps its title, also after Undo. The same text, link (title aside) or image is one item, and the newest replaces it. `copy` leaves the order alone. Limits: 20 items, 50,000,000 bytes of images. An item expires when its age reaches the lifetime. `clearAll` calls `clear()` only when the count is still the last one seen and that copy is an item in the history, in its clean or original form; it never reads the clipboard to find out. When several items match that copy, one of them left in the history is enough. Erasing covers the last cleaned link too: `remove` forgets it when the removed item holds its clean or original link, and `removeExpired` forgets it when its own age reaches the lifetime. Undo writes even after a newer copy, because it is a click. With history off, a copy with a type outside `allowedLinkTypes` is not read. A test checks that the clipboard types are neither `Encodable` nor `CustomStringConvertible`. Public structs get public initializers. **Step 4: Run (PASS).**
- [ ] **Step 5: Commit** "Add the in-memory clipboard history".

### Task 5: The clipboard controller

**Files:**
- Create: `boringNotch/Sakina/Tools/SystemClipboard.swift`, `ClipboardController.swift`, `LinkCleanedActivity.swift`; in the kit `Notch/ToolsActivities.swift` and `ToolsActivitiesTests.swift`
- Modify: `boringNotch/Sakina/Notch/Activities/NotchActivities.swift`, `boringNotch/Sakina/Settings/SakinaDefaults.swift`

**Interfaces:**
- Consumes: `ClipboardRecorder`, `NotchSlotController`, `NotchActivityContent`, `NotificationCenter.observe`, `ScreenLock`.
- Produces:
```swift
@MainActor final class SystemClipboard: ClipboardAccess { init(_ pasteboard: NSPasteboard = .general) }
@MainActor @Observable final class ClipboardController {
    enum Access { case allowed, willAsk, blocked }
    static let shared: ClipboardController
    let recorder: ClipboardRecorder
    private(set) var access: Access
    private(set) var isPaused: Bool                        // saved as clipboardPaused; both switches off clears it
    func start()
    func turnOn()                                          // both switches
    func setPaused(_ paused: Bool)
    func refreshAccess()
}
extension Defaults.Keys {
    recordsClipboard: Bool false, cleansLinks: Bool false, clipboardPaused: Bool false, clipboardLifetime: ClipboardLifetime .day,
    neverRecordApps: Set<String> ClipboardFilter.defaultNeverRecord, skipsSecrets: Bool true, alertLinkCleaned: Bool true
}
```

**From the review of the kit, 2026-12-25:**
- The real clipboard's `typeNames` are the `pasteboard.types` that are in `neverReadTypes`, looked at first and returned alone. Without one, they are the names of its `pasteboardItems`. `NSPasteboard.types` alone adds aliases, `dyn.…` ones too, and would block even plain links. The trial decodes a `dyn.…` name before allowing it.
- `write` and `clear` give the count that `clearContents()` gives, never a `changeCount` read afterwards.
- Turning history off calls `eraseHistory()`, not `clearAll()`. Turning cleaning off calls `forgetLastCleaning()`. The expiry task uses the recorder's `nextExpiry`.
- `skipCurrentCopy()` on start, resume, wake and unlock. Right before `takeSinceLastCheck()`, pass the app in front to `activated` again, since its notice may be late.

- [ ] **Step 1: Build the timer.** `DispatchSource`, every 1 s with 300 ms leeway. It exists only while a switch is on, access is not `.blocked`, and the Mac is not paused, asleep or locked. Every start calls `skipCurrentCopy()`. A new copy is read 50 ms after the check that saw it, and not later than 100 ms; otherwise the next check looks again.
- [ ] **Step 2: Track the apps in front.** `didActivateApplicationNotification` feeds `FrontApps.activated`, and each check passes `takeSinceLastCheck()`.
- [ ] **Step 3: Expire without the check.** One task sleeps until `nextExpiry`, and wake runs it again. Turning history off calls `eraseHistory()`. Pausing keeps the items.
- [ ] **Step 4: Read the paste permission.** On macOS 15.4 and later `accessBehavior` `.alwaysDeny` is `.blocked`, `.ask` and `.default` are `.willAsk`, and `.alwaysAllow` is `.allowed`. Before 15.4 it is `.allowed`. It is read on start, on unlock and when the page opens.
- [ ] **Step 5: Post the notice,** as `NotchRequest.linkCleaned()` in `ToolsActivities.swift` with a test of its level and of losing to the adhan and a task alert, when `check` returns a cleaned link and `alertLinkCleaned` is on: id `linkCleaned`, `.notice`, wings, 3 s, `skip`, `unlessNotchHidden`, no hover block. It shows "Link cleaned" and the number of trackers, never the link.
- [ ] **Step 6: Check in the harness** with a uniquely named pasteboard and the text `sakina-leak-check-7431`: record it, clean one link, then search the harness's container, its defaults and `/usr/bin/log show --last 5m --process <harness>` for the text. Expected: no match, the link is replaced within 1.3 s, and with both switches off a counter in the harness's fake shows no `changeCount` read for 5 s.
- [ ] **Step 7: Commit** "Watch the clipboard while it is turned on".

### Task 6: Tools tab and clipboard page

**Files:**
- Create: `boringNotch/Sakina/Tools/ToolsTabView.swift`, `ToolsPage.swift`, `ToolsNotchState.swift`, `ClipboardPageView.swift`
- Modify: `boringNotch/enums/generic.swift` (`NotchViews.tools`), `boringNotch/components/Tabs/TabSelectionView.swift`, `TabButton.swift` (the width), `boringNotch/ContentView.swift` (one case), `WorshipNotchState.swift` (its `Scope`), `Localizable.xcstrings`

**Interfaces:**
- Produces:
```swift
enum ToolsPage: String, RailPage, Defaults.Serializable { case clipboard }   // "toolsPage"; system and shortcuts come in 5b
@MainActor @Observable final class ToolsNotchState { var showsClipboard: Bool }   // one per notch
```

- [ ] **Step 1: Add the tab** (`wrench.and.screwdriver.fill`) after Today, and give every tab `maxWidth: 34` in place of its side padding, so that a sixth tab shrinks them all. Its label is `Tools`.
- [ ] **Step 2: Build the page states:** both off (three lines and "Turn on"), blocked by macOS, history list, empty list, paused, and cleaning only (last cleaned link, "Undo", "Turn on history"). On `.willAsk` the first page adds its line from the copy table.
- [ ] **Step 3: Build the list.** Two columns of 34 pt items in `ScrollArea`, one line each: icon or thumbnail, text, app and age, "cleaned". A click copies and shows "Copied" for 1 s. The menu has "Copy original link" (cleaned only) and "Remove". Thumbnails are made once, at 52 × 44 pixels, off the main thread.
- [ ] **Step 4: Cover it when a hover opens the notch.** `showsClipboard` turns false at every opening and on lock. It turns true when the user clicks the cover, the tab or the side icon. While false the page shows only "Click to show what you copied", and the items are not in the view or in accessibility.
- [ ] **Step 5: Build and render** ar and en: every state above, 20 items, a 400-letter line, a mixed Arabic and English line, covered. Also Prayer and Today, unchanged. Expected: matches sections 1 and 2, and five tabs clear the camera.
- [ ] **Step 6: Commit** "Add the Tools tab with the clipboard page".

### Task 7: Settings → Tools and Settings → Alerts, then PR 5a

**Files:**
- Create: `boringNotch/Sakina/Tools/ToolsSettingsView.swift`, `AlertsSettingsView.swift`
- Modify: `SettingsView.swift` (two entries after "Today"), `SettingsNavigation.swift` (`showToolsSettings()`), `Localizable.xcstrings`, README, roadmap

- [ ] **Step 1: Build the Clipboard section** in the mockup's order. "Never record from" lists apps with icon and name, a remove button, and "Add…" with an open panel limited to applications; it saves the bundle identifier. "Clear history now" is disabled when there is nothing to clear.
- [ ] **Step 2: Build Alerts** with four rows: adhan opens Prayer, dhikr reminder opens Worship, "Task start alert" is the switch of phase 4b (`taskAlert`, its existing string; it stays in Today too), "Cleaned links" is a switch. There is no switch for the adhan here.
- [ ] **Step 3: Build and render** ar and en. Expected: matches sections 6 and 7 for the rows that exist.
- [ ] **Step 4: Check the whole part.** Package tests and a Release build. `git diff origin/main -- '*.swift' | grep -nE '^\+.*(URLSession|[pP]rint\(|dump\(|NSLog|Logger|os_log|Codable|UserDefaults)'` shows nothing under `Clipboard/`, and nothing that carries clipboard content under `Tools/`. The entitlements file has no change.
- [ ] **Step 5: Measure the cost.** Run the harness for 60 s with both switches off, then on, notch closed, with `top -l 60 -stats pid,cpu,idlew`. Expected: about one more wake-up a second and no visible CPU. Put both numbers in the PR.
- [ ] **Step 6: Describe it in the README:** what is recorded, what is not, and that no app can recognise every password. Commit, and open PR 5a against `main`.
- [ ] **Step 7: The user's trial:** turn it on, copy from Passwords and from a browser's password extension, paste a cleaned link, hover, clear, quit and reopen (history empty).

### Task 7b: The shortcut recorder's Arabic text

The Arabic strings file of `KeyboardShortcuts` 2.4.0 has unescaped quotes in one line, so none of it loads and the recorder shows `record_shortcut`. Version 3.0.0 fixes the file, but it also rewrites how global shortcuts are registered, so that upgrade is its own work later.

**Files:**
- Create: `boringNotch/Sakina/Settings/ShortcutRecorderText.swift`
- Modify: `boringNotch/boringNotchApp.swift` (one call at launch), `Localizable.xcstrings` (the package's nine keys, `en` and `ar`, with the package's own wording)

- [ ] **Step 1:** At launch, find the package's resource bundle beside the app's resources. Only when `localizedString(forKey: "record_shortcut")` gives back the key itself, set that bundle object's class to a small `Bundle` subclass that asks the app's catalog when the package has no text. With a working file, in any language, nothing is changed.
- [ ] **Step 2:** In the harness, an empty recorder in Arabic says «سجل اختصاراً», and in English "Record Shortcut". **Step 3: Commit** "Show the shortcut recorder's text in Arabic".

### Task 8: System monitor

**Files:**
- Create: `…/System/SystemSample.swift`, `SystemReader.swift`, `boringNotch/Sakina/Tools/SystemMonitor.swift`, `SystemPageView.swift`
- Test: `SystemSampleTests.swift`

**Interfaces:**
- Produces:
```swift
public struct CPUTicks: Equatable, Sendable { public var busy, total: UInt64 }
public struct MemoryUse: Equatable, Sendable { public var used, total: UInt64; public var pressure: MemoryPressure }
public enum MemoryPressure: Sendable { case normal, warning, critical }        // 1, 2, 4
public struct NetworkBytes: Equatable, Sendable { public var received, sent: [String: UInt64] }  // by interface
public struct BatteryUse: Equatable, Sendable { public var percent: Int; public var cycles: Int?; public var isPluggedIn: Bool }
public struct SystemRates: Equatable, Sendable { public var cpu: Double; public var down, up: Double }   // 0…1, bytes a second
public enum SystemMath {
    public static func cpu(from old: CPUTicks, to new: CPUTicks) -> Double
    public static func rate(from old: [String: UInt64], to new: [String: UInt64], seconds: Double) -> Double
}
public struct SystemReader: Sendable { func cpu() -> CPUTicks?; func memory() -> MemoryUse?; func network() -> NetworkBytes?; func battery() -> BatteryUse? }
@MainActor @Observable final class SystemMonitor { func start(); func stop(); var points: [SystemRates] }   // last 30
```

**Part A, the kit, now.** Only the `SakinaKit` types above, their file and their test file. `SystemReader`, its `init()` and its four methods are public, and so are the initializers of the sample structs. `rate` adds up the interfaces present in both samples; one that went back counts as zero, unless both values fit in 32 bits and the step across the 32-bit wrap is under 2^31 bytes, which is a wrap and counts that step. No time passed gives zero. `cpu` stays between 0 and 1. `theRealReadingsAreSane` passes on a machine without a battery or a network. `SystemMonitor` is Part B.

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func cpuIsBusyOverTotal()                            // 30 of 120 new ticks == 0.25
@Test func noNewTicksIsZeroNotNaN()
@Test func aCounterThatWentBackIsZero()                    // cpu and rate
@Test func anInterfaceThatJustAppearedAddsNothing()
@Test func rateUsesTheRealTimeBetweenSamples()             // 6 MB over 3 s == 2 MB/s
@Test func theRealReadingsAreSane()                        // used <= total, total == physicalMemory, names start with "en"
```
- [ ] **Step 2: Run (FAIL), implement, run (PASS).** CPU per core from `host_processor_info`, summed, with its buffer freed each time. Memory used = internal − purgeable + wired + compressed pages, pressure from `kern.memorystatus_vm_pressure_level`. Network from `NET_RT_IFLIST2`, for `en*` only. On macOS 26.7.3 its counters arrive cut to 32 bits, so `rate` carries over a wrap. Battery from the power sources, cycles from `AppleSmartBattery`; no battery gives `nil`.
- [ ] **Commit Part A** "Add the system readings".

**Part B, the app, later.** Not before the coordinator gives the turn. Check all four readings inside the signed, sandboxed app first.

- [ ] **Step 3: Build the page** and add `system` to `ToolsPage`, which brings the rail. It samples every 2 s between `onAppear` and `onDisappear`, starts with an empty line, and shows a dash until the second sample. Rates are bytes in the app's language. The battery tile is absent when `nil`, and the other three widen.
- [ ] **Step 4: Render** ar and en: normal, first second, no battery, critical pressure. Expected: matches section 3. In the harness, `stop()` ends all reads within one interval, and ten opens and closes leave one timer at most.
- [ ] **Step 5: Commit** "Add the system monitor page".

### Task 9: Keep awake

**Files:**
- Create: `…/System/KeepAwakeSession.swift`, `boringNotch/Sakina/Tools/KeepAwake.swift`, `KeepAwakeActivities.swift`, `ShortcutsPageView.swift` (its top row)
- Modify: `SakinaDefaults.swift`, `ToolsActivities.swift` and its tests, `NotchActivities.swift`, `ToolsPage.swift` (`shortcuts`), `AlertsSettingsView.swift` (a "Keep awake ended" switch)
- Test: `KeepAwakeSessionTests.swift`

**Interfaces:**
- Produces:
```swift
public enum KeepAwakeLength: CaseIterable, Sendable { case halfHour, hour, twoHours, untilStopped }
public struct KeepAwakeSession: Equatable, Sendable {
    public enum End: Equatable, Sendable { case timeUp, lowBattery }
    public let length: KeepAwakeLength
    public let endsAt: Date?
    public init(length: KeepAwakeLength, startedAt: Date)
    public static func canStart(batteryPercent: Int?, isPluggedIn: Bool) -> Bool
    public func end(at now: Date, batteryPercent: Int?, isPluggedIn: Bool) -> End?
    public func timeLeft(at now: Date) -> TimeInterval?
}
@MainActor @Observable final class KeepAwake {
    static let shared: KeepAwake
    private(set) var session: KeepAwakeSession?
    func choose(_ length: KeepAwakeLength)                 // the active length again stops it
}
```

**Part A, the kit, now.** Only the `SakinaKit` types above, their file and their test file. Pure rules: no power assertion and no timer. Time up wins over low battery. `timeLeft` is never negative, and `nil` without an end. `KeepAwake` is Part B.

- [ ] **Step 1: Write the failing tests.**

```swift
@Test(arguments: [(KeepAwakeLength.halfHour, 1800.0), (.hour, 3600), (.twoHours, 7200)]) func endsWhenItsTimeIsUp(…)
@Test func untilStoppedHasNoEnd()
@Test func endsUnderTwentyPercentWithoutACharger()         // 20 goes on, 19 ends, 19 plugged in goes on
@Test func cannotStartUnderTwentyPercentWithoutACharger()
@Test func aMacWithoutABatteryNeverEndsForPower()
@Test func afterSleepingPastTheEndItIsOver()
```
- [ ] **Step 2: Run (FAIL), implement, run (PASS).**
- [ ] **Commit Part A** "Add the keep awake rules".

**Part B, the app, later.** Not before the coordinator gives the turn. The assertion's timeout is `timeLeft(at:)`.

- [ ] **Step 3: Hold the assertion.** `kIOPMAssertPreventUserIdleDisplaySleep` through `IOPMAssertionCreateWithDescription`, named "Sakina: keep awake", with a timeout equal to the length and the release action. The controller checks the end once at `endsAt`, on wake and on battery events. It keeps no repeating timer; the page redraws the time left once a minute while visible. Nothing is saved.
- [ ] **Step 4: Post the notices.** While on: id `keepAwake`, `.status`, wings, `untilWithdrawn`, `wait(until: nil)`, cup icon. After `timeUp` or `lowBattery`, and with `alertKeepAwakeEnded` (Bool, true) on: id `keepAwakeEnded`, `.notice`, 3 s, waits 1 minute. Stopping by hand posts nothing.
- [ ] **Step 5: Build the row** from section 4, with the battery line from the copy table while it is on. Lengths are disabled when `canStart` is false.
- [ ] **Step 6: Check in the harness** with a 5 second test length: `pmset -g assertions` lists the entry while on and not after, and killing the harness removes it. Render ar and en, on and off.
- [ ] **Step 7: Commit** "Add keep awake".

### Task 10: Shortcuts

**Files:**
- Create: `…/Shortcuts/ShortcutTiles.swift`, `boringNotch/Sakina/Tools/ShortcutRunner.swift`, `ShortcutTilesEditor.swift`
- Modify: `ShortcutsPageView.swift`, `ToolsSettingsView.swift`, `SakinaDefaults.swift` (`shortcutTiles`: `ShortcutTiles`, empty)
- Test: `ShortcutTilesTests.swift`

**Interfaces:**
- Produces:
```swift
public struct ShortcutTile: Codable, Identifiable, Equatable, Sendable {
    public enum Action: Codable, Equatable, Sendable { case shortcut(identifier: String), app(bundleIdentifier: String), link(URL) }
    public let id: UUID
    public var name: String
    public let action: Action
}
public struct ShortcutTiles: Codable, Equatable, Sendable {                   // at most 8
    public private(set) var tiles: [ShortcutTile]
    public mutating func add(_ tile: ShortcutTile) -> Bool
    public mutating func rename(_ id: UUID, to name: String)                   // blank is ignored
    public mutating func move(_ id: UUID, by places: Int)
    public mutating func remove(_ id: UUID)
    public static func link(from text: String) -> URL?
}
public struct SystemShortcut: Equatable, Sendable {
    public let name, identifier: String
    public static func list(from output: String) -> [SystemShortcut]           // shortcuts list --show-identifiers
}
@MainActor @Observable final class ShortcutRunner {
    enum State { case ready, running, failed, missing }
    func run(_ tile: ShortcutTile)
    func state(of tile: ShortcutTile) -> State
}
```

**Part A, the kit, now.** Only the `SakinaKit` types above, their file and their test file. `list(from:)` is tested with fixed strings; nothing runs `shortcuts`. A line ends with an identifier in brackets that is a valid UUID, or it is skipped. `link(from:)` trims, puts `https://` before text without a scheme if its host has a dot, and accepts only `http` and `https` with a host. `rename` trims. `move` past an end stops at it. Public structs get public initializers. `ShortcutRunner` is Part B.

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func theNinthTileIsRefused()
@Test func movingStopsAtBothEnds()
@Test(arguments: [("github.com", "https://github.com"), ("http://a.com/b", "http://a.com/b")]) func acceptsWebLinks(…)
@Test(arguments: ["", "hello", "file:///etc", "javascript:1", "shortcuts://run-shortcut?name=a"]) func refusesOtherLinks(…)
@Test func readsNamesThatContainBrackets()                 // "Resize (2x) (8C1F…-…)"
@Test func readsArabicNamesAndSkipsBrokenLines()
@Test func survivesSavingAndLoading()
```
- [ ] **Step 2: Run (FAIL), implement, run (PASS).**
- [ ] **Commit Part A** "Add the shortcut tile rules".

**Part B, the app, later.** Not before the coordinator gives the turn. The editor refuses a blank name and gives every tile a new id.

- [ ] **Step 3: Build the runner** the way Task 1 settled. Shortcuts run by identifier, off the main thread, with output thrown away. A tile already `running` ignores clicks. A failure is kept until the tile is clicked again. Apps and links open with `NSWorkspace`. The notch closes right after the click.
- [ ] **Step 4: Build the tiles and the editor.** Real app icons. A tile whose app or shortcut is gone is dimmed with "No longer exists"; that is checked when the page or Settings opens, never on a timer. "Add" opens Settings → Tools with its menu: shortcut (a list with search), app, link.
- [ ] **Step 5: Check the runner** in the harness with a stand-in executable: one that sleeps 5 s (a second click starts nothing, the main thread stays free), and one that exits 1 (the tile says "Couldn't run"). Render ar and en: empty, eight tiles, a long name, failed, missing. Expected: matches sections 4 and 6.
- [ ] **Step 6: Commit** "Add one-tap shortcuts".

### Task 11: Battery alerts

**Files:**
- Create: `…/System/BatteryAlerts.swift`
- Modify: `BoringViewCoordinator.toggleExpandingView` and `Notch/Activities/PowerActivity.swift` (the power notice), `BatteryStatusViewModel.swift` (tells the alerts what changed), `ToolsActivities.swift` and its tests, `SakinaDefaults.swift`, `AlertsSettingsView.swift`, `SettingsView.swift` (remove the old switch from Battery)
- Test: `BatteryAlertsTests.swift`

**Interfaces:**
- Produces:
```swift
public struct BatteryAlerts: Sendable {
    public enum Alert: Equatable, Sendable { case low(Int), full }
    public mutating func update(percent: Int, isPluggedIn: Bool) -> Alert?
}
public struct PowerAlertSwitches: Equatable, Sendable {
    public var charger, low, full: Bool                    // true, true, false
    public init(oldSwitch: Bool?)                          // false turns all three off
}
// Defaults: alertCharger, alertLowBattery, alertFullyCharged
```

**Part A, the kit, now.** Only the `SakinaKit` types above, their file and their test file. `BatteryAlerts` gets a public `init()`. Each level warns once until a charger is connected. After that, the first reading without a charger at or under a level warns again, with the lowest level reached. The first reading only marks the levels already passed. Full is announced once when a plugged-in Mac reaches 100, and again only after a reading under 100 without a charger, so 99 and 100 taking turns stay quiet. `PowerAlertSwitches` with `true` or `nil` gives true, true, false.

- [ ] **Step 1: Write the failing tests.**

```swift
@Test func warnsOnceAtTwentyAndOnceAtTen()                 // 21, 20, 19, 10, 9 gives low(20) at 20 and low(10) at 10
@Test func aJumpPastBothWarnsOnce()                        // 25 to 8 gives low(10)
@Test func theFirstReadingNeverWarns()
@Test func pluggingInArmsTheWarningsAgain()
@Test func noLowWarningWhilePluggedIn()
@Test func fullMeansOneHundredAndPluggedInOnce()           // a charge limit of 80% is not full
@Test func anOldOffTurnsAllThreeOff()
@Test func noOldValueUsesTheDefaults()
```
- [ ] **Step 2: Run (FAIL), implement, run (PASS).**
- [ ] **Commit Part A** "Add the battery alert rules".

**Part B, the app, later.** Not before the coordinator gives the turn. Give `BatteryAlerts` real readings only: upstream's level starts at 0, and a first reading of 0 would silence the warnings.

- [ ] **Step 3: Move the switch once,** at launch, when the new keys do not exist: read the stored `showPowerStatusNotifications`, write the three keys. The old key stays, unused, so that going back a version keeps the choice.
- [ ] **Step 4: Post.** All power alerts share the id `power`, so the newest replaces the last. `NotchRequest.power()` stays as it is for the charger, Low Power Mode (`alertCharger`) and full; low battery gets its own request with the same id that waits 1 minute. The old key is read in one place, `toggleExpandingView`. Upstream also posts "Full charge" when charging stops at the top; `BatteryAlerts` announces that instead, under `alertFullyCharged`, so it never shows twice. Upstream's status texts are plain English strings in `BatteryStatusViewModel`: the texts we show get catalog keys in both languages. Feed `BatteryAlerts` from the published level and power source once the first real reading is in.
- [ ] **Step 5: Render** ar and en: charger, low 20, low 10, full, and Settings → Battery without the switch. **Step 6: Commit** "Split the power alerts and warn on low battery".

### Task 12: AirDrop alert

**Files:**
- Create: `boringNotch/Sakina/Tools/AirDropSent.swift`
- Modify: `boringNotch/models/SharingStateManager.swift` (`SharingLifecycleDelegate`), `QuickShareService.swift` and `ShelfItemViewModel.swift` (where the delegates are made), `SakinaDefaults.swift` (`alertAirDropSent`: Bool, false until the user has seen it work), `ToolsActivities.swift` and its tests, `AlertsSettingsView.swift`

**Interfaces:**
- Produces:
```swift
@MainActor final class AirDropSent {
    static let shared: AirDropSent
    func hold(_ delegate: SharingLifecycleDelegate, for service: NSSharingService)
    func finished(_ delegate: SharingLifecycleDelegate, succeeded: Bool)
}
```

- [ ] **Step 1: Keep listening past two seconds.** A sharing service holds its delegate weakly, and upstream lets go of it after 2 s. When the service is AirDrop (same title as `NSSharingService(named: .sendViaAirDrop)`), `hold` keeps the delegate until `didShareItems`, `didFailToShareItems` or one hour. The notch may still close after 2 s as today, and `onFinish` still runs once.
- [ ] **Step 2: Keep the file open.** Upstream also ends access to the file after those 2 s. For AirDrop, `onEnd` waits for the real end.
- [ ] **Step 3: Post** on success: id `airDropSent`, `.system`, wings, 3 s, `skip`, "Sent". A failure posts nothing, because macOS shows its own message.
- [ ] **Step 4: Check with the user's phone:** a small file, a file that takes over 10 s, a declined one, a cancelled one. Expected: "Sent" after the first two only, at the end of the transfer. If macOS reports success for a declined file, or reports before the transfer ends, remove the alert and its row, keep Step 2, and say so in the spec.
- [ ] **Step 5: Commit** "Say when an AirDrop from the shelf was sent".

### Task 13: Whole-phase check, then PR 5b

- [ ] **Step 1:** Package tests and a Release build. The diff check from Task 7. No change to entitlements.
- [ ] **Step 2: Alerts together** in the harness: a cleaned link during an adhan is dropped, low battery during an adhan shows and the adhan returns, "Keep awake ended" waits behind a task alert, the cup returns after music stops, and nothing from this phase except power alerts shows while locked.
- [ ] **Step 3: Cost.** Repeat Task 7's measurement with keep awake on as well. Expected: no more wake-ups than in 5a.
- [ ] **Step 4: Render** every page and both Settings pages in ar and en, and compare with the mockup.
- [ ] **Step 5:** Update the README and roadmap. Open PR 5b against `main`. The user's trial covers shortcuts, keep awake and the AirDrop alert.
