import Foundation
import Testing
@testable import SakinaKit

struct LockScreenGateTests {
    private func gate(isOn: Bool = true) -> LockScreenGate {
        LockScreenGate(isOn: isOn, macOSVersion: 26)
    }

    @Test func theOldSwitchIsKept() {
        #expect(gate(isOn: false).status(isAvailable: true) == .off)
        #expect(gate(isOn: true).status(isAvailable: true) == .on)
    }

    @Test func aMarkLeftBehindTurnsItOff() {
        var gate = gate()
        gate.willTouchSkyLight()
        gate.launched(macOSVersion: 26)
        #expect(gate.status(isAvailable: true) == .offAfterCrash)
        gate.launched(macOSVersion: 26)
        #expect(gate.status(isAvailable: true) == .offAfterCrash)
        gate.turn(on: true, macOSVersion: 26)
        gate.launched(macOSVersion: 26)
        #expect(gate.status(isAvailable: true) == .on)
    }

    @Test func aSettledMarkDoesNot() {
        var gate = gate()
        gate.willTouchSkyLight()
        gate.settled()
        gate.launched(macOSVersion: 26)
        #expect(gate.status(isAvailable: true) == .on)
    }

    @Test func theMarkSurvivesSaving() throws {
        var gate = gate()
        gate.willTouchSkyLight()
        gate = try JSONDecoder().decode(LockScreenGate.self, from: JSONEncoder().encode(gate))
        gate.launched(macOSVersion: 26)
        #expect(gate.status(isAvailable: true) == .offAfterCrash)
    }

    @Test func aNewMacOSTurnsItOffOnce() {
        var gate = gate()
        gate.launched(macOSVersion: 27)
        #expect(gate.status(isAvailable: true) == .offAfterUpdate)
        gate.launched(macOSVersion: 27)
        #expect(gate.status(isAvailable: true) == .offAfterUpdate)
        gate.turn(on: true, macOSVersion: 27)
        gate.launched(macOSVersion: 27)
        #expect(gate.status(isAvailable: true) == .on)
    }

    @Test func aNewMacOSDoesNotTouchAnOffSwitch() {
        var gate = gate(isOn: false)
        gate.launched(macOSVersion: 27)
        #expect(gate.status(isAvailable: true) == .off)
    }

    @Test func missingFunctionsWinOverEverything() {
        #expect(gate().status(isAvailable: false) == .unavailable)
        #expect(gate(isOn: false).status(isAvailable: false) == .unavailable)
    }
}

struct SkyLightFunctionsTests {
    private static let names = [
        "SLSMainConnectionID", "SLSSpaceCreate", "SLSSpaceSetAbsoluteLevel", "SLSShowSpaces",
        "SLSSpaceAddWindowsAndRemoveFromSpaces",
    ]
    private static var someFunction: UnsafeMutableRawPointer? {
        dlsym(UnsafeMutableRawPointer(bitPattern: -2), "getpid")
    }

    @Test(arguments: names)
    func oneMissingFunctionMeansNoTable(name: String) {
        #expect(SkyLightFunctions { $0 == name ? nil : Self.someFunction } == nil)
    }

    @Test func thisMacOSHasEveryFunction() {
        #expect(SkyLightFunctions.system() != nil)
    }

    @Test func onlyTheFiveFunctionsAreNeeded() {
        #expect(SkyLightFunctions { Self.names.contains($0) ? Self.someFunction : nil } != nil)
    }
}

struct HeadphoneDetectorTests {
    private let speakers = AudioOutput(uid: "built-in", transport: .builtIn, terminal: .speaker)
    private let earbuds = AudioOutput(uid: "earbuds", transport: .bluetooth, terminal: .unknown)

    private let jackDevice = AudioOutput(uid: "jack", transport: .builtIn, terminal: .headphones)
    private let jackSource = AudioOutput(uid: "built-in", transport: .builtIn, terminal: .headphones)

    private func alerts(after first: AudioOutput?, _ outputs: AudioOutput?...) -> [Bool] {
        var detector = HeadphoneDetector(connected: [first].compactMap { $0 })
        return outputs.map { detector.changed(to: $0, connected: [$0].compactMap { $0 }) }
    }

    @Test func connectingBluetoothHeadphonesShows() {
        #expect(alerts(after: speakers, earbuds) == [true])
    }

    @Test func pluggingInWiredHeadphonesShows() {
        #expect(alerts(after: speakers, jackDevice, speakers, jackDevice) == [true, false, true])
    }

    @Test func pluggingIntoTheBuiltInOutputShows() {
        #expect(alerts(after: speakers, jackSource, jackSource, speakers, jackSource) == [true, false, false, true])
    }

    @Test func wiredHeadphonesPluggedInAtLaunchShowOnlyAfterReplugging() {
        #expect(alerts(after: jackDevice, jackDevice, speakers, jackDevice) == [false, false, true])
        #expect(alerts(after: jackSource, jackSource, speakers, jackSource) == [false, false, true])
    }

    @Test func pluggingInAgainWhileAnotherOutputIsInUseShowsWhenChosen() {
        var detector = HeadphoneDetector(connected: [jackSource, earbuds])
        let results = [(earbuds, speakers), (earbuds, jackSource), (jackSource, jackSource), (earbuds, jackSource), (jackSource, jackSource)]
            .map { detector.changed(to: $0, connected: [$1, earbuds]) }
        #expect(results == [false, false, true, false, false])
    }

    @Test(arguments: [
        AudioOutput(uid: "box", transport: .bluetooth, terminal: .speaker),
        AudioOutput(uid: "display", transport: .other, terminal: .unknown),
    ])
    func speakersAndDisplaysDoNot(output: AudioOutput) {
        #expect(alerts(after: speakers, output) == [false])
    }

    @Test func headphonesConnectedBeforeLaunchDoNot() {
        #expect(alerts(after: earbuds, earbuds) == [false])
    }

    @Test func theSameHeadphonesReportedTwiceShowOnce() {
        #expect(alerts(after: nil, earbuds, earbuds) == [true, false])
    }

    @Test func choosingConnectedHeadphonesAgainDoesNot() {
        var detector = HeadphoneDetector(connected: [speakers])
        let both = [speakers, earbuds]
        let results = [earbuds, speakers, earbuds].map { detector.changed(to: $0, connected: both) }
        #expect(results == [true, false, false])
    }

    @Test func theDeviceListMayChangeBeforeTheOutput() {
        var detector = HeadphoneDetector(connected: [speakers])
        let both = [speakers, earbuds]
        let results = [speakers, earbuds].map { detector.changed(to: $0, connected: both) }
        #expect(results == [false, true])
    }

    @Test func headphonesConnectedBeforeLaunchDoNotWhenChosenLater() {
        var detector = HeadphoneDetector(connected: [speakers, earbuds])
        let result = detector.changed(to: earbuds, connected: [speakers, earbuds])
        #expect(!result)
    }

    @Test func connectingAgainAfterTheSpeakersShowsAgain() {
        #expect(alerts(after: earbuds, speakers, earbuds, nil) == [false, true, false])
    }

    @Test(arguments: [
        (0x6864_7068, .headphones), (0x6864_706E, .headphones), (0x0302, .headphones), (0x0402, .headphones),
        (0x7370_6B72, .speaker), (0x6973_706B, .speaker), (0x0301, .speaker), (0, .unknown),
    ] as [(UInt32, AudioOutput.Terminal)])
    func terminalCodes(code: UInt32, expected: AudioOutput.Terminal) {
        #expect(AudioOutput.Terminal(code: code) == expected)
    }
}
