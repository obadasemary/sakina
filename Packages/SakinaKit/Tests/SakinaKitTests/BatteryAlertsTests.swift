import Testing
import SakinaKit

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
}
