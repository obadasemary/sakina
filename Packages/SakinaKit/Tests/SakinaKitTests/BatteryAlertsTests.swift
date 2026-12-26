import Foundation
import SakinaKit
import Testing

struct BatteryAlertsTests {
    private func alerts(_ readings: [(Int, Bool)]) -> [BatteryAlerts.Alert?] {
        var battery = BatteryAlerts()
        return readings.map { battery.update(percent: $0.0, isPluggedIn: $0.1) }
    }

    private func unplugged(_ percents: Int...) -> [BatteryAlerts.Alert?] {
        alerts(percents.map { ($0, false) })
    }

    @Test func warnsOnceAtTwentyAndOnceAtTen() {
        #expect(unplugged(21, 20, 19, 10, 9) == [nil, .low(20), nil, .low(10), nil])
    }

    @Test func aLevelThatTakesTurnsWarnsOnce() {
        #expect(unplugged(21, 20, 21, 20) == [nil, .low(20), nil, nil])
    }

    @Test func aJumpPastBothWarnsOnce() {
        #expect(unplugged(25, 8, 15, 7) == [nil, .low(10), nil, nil])
    }

    @Test func theFirstReadingNeverWarns() {
        #expect(unplugged(8) == [nil])
        #expect(unplugged(20) == [nil])
        #expect(alerts([(100, true)]) == [nil])
    }

    @Test func theFirstReadingMarksOnlyTheLevelsAlreadyPassed() {
        #expect(unplugged(15, 14, 10) == [nil, nil, .low(10)])
        #expect(unplugged(8, 7) == [nil, nil])
    }

    @Test func pluggingInArmsTheWarningsAgain() {
        #expect(alerts([(21, false), (9, false), (9, true), (8, false), (15, false)])
            == [nil, .low(10), nil, .low(10), nil])
        #expect(alerts([(15, false), (15, true), (15, false)]) == [nil, nil, .low(20)])
        #expect(alerts([(15, true), (15, false)]) == [nil, .low(20)])
    }

    @Test func noLowWarningWhilePluggedIn() {
        #expect(alerts([(50, true), (20, true), (5, true)]) == [nil, nil, nil])
    }

    @Test func fullMeansOneHundredAndPluggedInOnce() {
        #expect(alerts([(79, true), (80, true), (80, true)]) == [nil, nil, nil])
        #expect(alerts([(99, true), (100, true), (99, true), (100, true)]) == [nil, .full, nil, nil])
        #expect(alerts([(99, false), (100, false)]) == [nil, nil])
    }

    @Test func fullComesBackOnlyAfterAReadingUnderOneHundredWithoutACharger() {
        #expect(alerts([(99, true), (100, true), (100, false), (100, true)]) == [nil, .full, nil, nil])
        #expect(alerts([(99, true), (100, true), (99, false), (100, true)]) == [nil, .full, nil, .full])
    }

    @Test func aFullBatteryAtTheFirstReadingStaysQuiet() {
        #expect(alerts([(100, true), (100, true)]) == [nil, nil])
        #expect(alerts([(100, false), (100, true)]) == [nil, nil])
        #expect(alerts([(100, true), (99, false), (100, true)]) == [nil, nil, .full])
    }

    @Test func anOldOffTurnsAllThreeOff() {
        let switches = PowerAlertSwitches(oldSwitch: false)
        #expect([switches.charger, switches.low, switches.full] == [false, false, false])
    }

    @Test func noOldValueUsesTheDefaults() {
        for old in [nil, true] {
            let switches = PowerAlertSwitches(oldSwitch: old)
            #expect([switches.charger, switches.low, switches.full] == [true, true, false])
        }
    }

    @Test func theSwitchMovesOnlyWhileNoNewKeyIsStored() throws {
        let name = "PowerAlertSwitches-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let new = ["charger", "low", "full"]
        func moved() -> PowerAlertSwitches? {
            PowerAlertSwitches(movedFrom: "old", to: new, in: defaults, domain: name)
        }
        defaults.register(defaults: ["old": true, "charger": true, "low": true, "full": false])
        #expect(defaults.object(forKey: "charger") != nil)
        #expect(moved() == nil)
        defaults.set(1, forKey: "other")
        #expect(moved() == PowerAlertSwitches(oldSwitch: nil))
        defaults.set(false, forKey: "old")
        #expect(moved() == PowerAlertSwitches(oldSwitch: false))
        for key in new {
            defaults.set(true, forKey: key)
            #expect(moved() == nil)
            defaults.removeObject(forKey: key)
        }
        defaults.set(true, forKey: "old")
        #expect(moved() == PowerAlertSwitches(oldSwitch: true))
    }
}
