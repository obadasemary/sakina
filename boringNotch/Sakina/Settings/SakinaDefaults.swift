import Defaults
import SakinaKit

extension PrayerSettings: @retroactive Defaults.Serializable {}
extension PrayerLocation: @retroactive Defaults.Serializable {}

extension Defaults.Keys {
    static let prayerSettings = Key<PrayerSettings?>("prayerSettings")
    static let prayerLocation = Key<PrayerLocation?>("prayerLocation")
    static let lastAutomaticLocation = Key<PrayerLocation?>("lastAutomaticLocation")
    static let useAutomaticLocation = Key<Bool>("useAutomaticLocation", default: true)
    static let hijriDayOffset = Key<Int>("hijriDayOffset", default: 0)
}
