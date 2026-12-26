import Defaults
import SakinaKit

extension PrayerPreferences: @retroactive Defaults.Serializable {}
extension PrayerLocation: @retroactive Defaults.Serializable {}
extension PrayerAlertMode: @retroactive Defaults.Serializable {}
extension AdhanVoice: Defaults.Serializable {}
extension TasbeehTarget: @retroactive Defaults.Serializable {}
extension ReminderSchedule: @retroactive Defaults.Serializable {}
extension FocusLengths: @retroactive Defaults.Serializable {}
extension ClipboardLifetime: @retroactive Defaults.Serializable {}
extension ShortcutTiles: @retroactive Defaults.Serializable {}
extension IslandStyle: @retroactive Defaults.Serializable {}
extension LookColor: @retroactive Defaults.Serializable {}
extension ClockStyle: @retroactive Defaults.Serializable {}
extension ClockFont: @retroactive Defaults.Serializable {}
extension CompanionPresence: @retroactive Defaults.Serializable {}
extension LockScreenGate: @retroactive Defaults.Serializable {}

extension Defaults.Keys {
    static let prayerPreferences = Key<PrayerPreferences>("prayerSettings", default: PrayerPreferences())
    static let prayerLocation = Key<PrayerLocation?>("prayerLocation")
    static let lastAutomaticLocation = Key<PrayerLocation?>("lastAutomaticLocation")
    static let useAutomaticLocation = Key<Bool>("useAutomaticLocation", default: true)
    static let hijriDayOffset = Key<Int>("hijriDayOffset", default: 0)
    static let adhanVolume = Key<Double>("adhanVolume", default: 1)
    static let adhanVoice = Key<AdhanVoice>("adhanVoice", default: .ahmedBukhari)
    static let quietsAdhanInMacFocus = Key<Bool>("quietsAdhanInMacFocus", default: false)
    static let worshipPage = Key<WorshipPage>("worshipPage", default: .times)
    static let dayPage = Key<DayPage>("todayPage", default: .overview)
    static let showsSunnah = Key<Bool>("showsSunnah", default: true)
    static let quranDailyPages = Key<Int>("quranDailyPages", default: 4)
    static let quranCurrentPage = Key<Int>("quranCurrentPage", default: 1)
    static let tasbeehPhrase = Key<String>("tasbeehPhrase", default: AdhkarLibrary.tasbeehPhrases[0])
    static let tasbeehTarget = Key<TasbeehTarget>("tasbeehTarget", default: .thirtyThree)
    static let lastSurah = Key<Int>("lastSurah", default: 1)
    static let defaultReciter = Key<Reciter.ID>("defaultReciter", default: "mahmoud-husary/r1")
    static let showsVerses = Key<Bool>("showsVerses", default: true)
    static let dhikrReminder = Key<ReminderSchedule>("dhikrReminder", default: ReminderSchedule())
    static let taskAlert = Key<Bool>("taskAlert", default: true)
    static let taskAlertSound = Key<Bool>("taskAlertSound", default: false)
    static let focusLengths = Key<FocusLengths>("focusLengths", default: FocusLengths())
    static let focusSound = Key<Bool>("focusSound", default: true)
    static let focusGoalMinutes = Key<Int>("focusGoalMinutes", default: 120)
    static let focusMode = Key<FocusMode>("focusMode", default: .pomodoro)
    static let focusTimerMinutes = Key<Int>("focusTimerMinutes", default: 25)
    static let toolsPage = Key<ToolsPage>("toolsPage", default: .clipboard)
    static let recordsClipboard = Key<Bool>("recordsClipboard", default: false)
    static let cleansLinks = Key<Bool>("cleansLinks", default: false)
    static let clipboardPaused = Key<Bool>("clipboardPaused", default: false)
    static let clipboardLifetime = Key<ClipboardLifetime>("clipboardLifetime", default: .day)
    static let neverRecordApps = Key<Set<String>>("neverRecordApps", default: ClipboardFilter.defaultNeverRecord)
    static let skipsSecrets = Key<Bool>("skipsSecrets", default: true)
    static let shortcutTiles = Key<ShortcutTiles>("shortcutTiles", default: ShortcutTiles())
    static let alertCharger = Key<Bool>("alertCharger", default: true)
    static let alertLowBattery = Key<Bool>("alertLowBattery", default: true)
    static let alertFullyCharged = Key<Bool>("alertFullyCharged", default: false)
    static let alertAirDropSent = Key<Bool>("alertAirDropSent", default: false)
    static let alertLinkCleaned = Key<Bool>("alertLinkCleaned", default: true)
    static let alertKeepAwakeEnded = Key<Bool>("alertKeepAwakeEnded", default: true)
    static let alertHeadphones = Key<Bool>("alertHeadphones", default: true)
    static let lockScreenGate = Key<LockScreenGate?>("lockScreenGate")
    static let lockScreenMedia = Key<Bool>("lockScreenMedia", default: true)
    static let lockScreenTimer = Key<Bool>("lockScreenTimer", default: true)
    static let lockScreenHeadphones = Key<Bool>("lockScreenHeadphones", default: true)
    static let lockScreenCharging = Key<Bool>("lockScreenCharging", default: true)
    static let lockScreenAdhan = Key<Bool>("lockScreenAdhan", default: true)
    static let lockScreenCover = Key<Bool>("lockScreenCover", default: true)
    static let islandStyle = Key<IslandStyle>("islandStyle", default: .night)
    static let lookColor = Key<LookColor>("lookColor", default: .sky)
    static let showsHorizon = Key<Bool>("showsHorizon", default: true)
    static let clockStyle = Key<ClockStyle>("clockStyle", default: .horizon)
    static let showsClock = Key<Bool>("showsClock", default: true)
    static let clockFont = Key<ClockFont>("clockFont", default: .plain)
    static let homeColumn = Key<HomeColumn?>("homeColumn")
    static let companionShape = Key<CompanionShape>("companionShape", default: .lantern)
    static let companionLight = Key<LookColor>("companionLight", default: .gold)
    static let companionMotion = Key<CompanionMotion>("companionMotion", default: .sway)
    static let companionPresence = Key<CompanionPresence>("companionPresence", default: .always)

    static func prayerAlertMode(for prayer: SakinaPrayer) -> Key<PrayerAlertMode> {
        Key("prayerAlertMode-\(prayer.rawValue)", default: .adhan)
    }
}
