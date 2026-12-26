import Foundation
import Testing
@testable import SakinaKit

struct SavedFocusSessionTests {
    private static let stretch = """
    {"id":"00000000-0000-0000-0000-000000000001","seconds":0,"startedAt":800000000,"taskName":"Report"}
    """
    private static let doneStretch = """
    {"id":"00000000-0000-0000-0000-000000000001","seconds":1500,"startedAt":800000000}
    """
    private static let lengths = """
    {"pomodoro":{"lengths":{"focus":25,"longBreak":15,"shortBreak":5}}}
    """

    @Test func aRunningPomodoroKeepsItsForm() throws {
        let session = try session("""
        {"counted":60,"countingFrom":{"awakeTime":1060,"date":800000060},"current":\(Self.stretch),"isOver":false,\
        "isPaused":false,"mode":\(Self.lengths),"phase":"focus","round":2,"taskName":"Report","unreported":[]}
        """)
        #expect(session.mode == .pomodoro(FocusLengths()))
        #expect(session.phase == .focus)
        #expect(session.round == 2)
        #expect(session.taskName == "Report")
        #expect(session.isRunning)
        #expect(session.remaining(at: moment(90)) == 1410)
        #expect(session.stretch(at: moment(90))?.taskName == "Report")
        #expect(session.stretch(at: moment(90))?.startedAt == moment(0).date)
    }

    @Test func aRunningTimerKeepsItsEnd() throws {
        var session = try session("""
        {"counted":60,"countingFrom":{"awakeTime":1060,"date":800000060},"current":\(Self.stretch),"isOver":false,\
        "isPaused":false,"mode":{"timer":{"minutes":25}},"phase":"focus","round":1,"taskName":"Report",\
        "timerEnd":800001500,"unreported":[]}
        """)
        #expect(session.mode == .timer(minutes: 25))
        #expect(session.remaining(at: moment(90)) == 1410)
        let events = session.advance(to: moment(1500))
        #expect(events.map(\.ending) == [.timer])
        #expect(events.map(\.at) == [moment(1500).date])
    }

    @Test func aPausedTimerKeepsItsTimeLeft() throws {
        let session = try session("""
        {"counted":60,"current":\(Self.stretch),"isOver":false,"isPaused":true,"mode":{"timer":{"minutes":25}},\
        "phase":"focus","round":1,"taskName":"Report","timerLeft":1200,"unreported":[]}
        """)
        #expect(session.isPaused)
        #expect(session.remaining(at: moment(5000)) == 1200)
        #expect(session.elapsed(at: moment(5000)) == 60)
    }

    @Test func aStopwatchWithoutATaskKeepsItsForm() throws {
        let session = try session("""
        {"counted":4000,"current":\(Self.doneStretch),"isOver":false,"isPaused":true,"mode":{"stopwatch":{}},\
        "phase":"focus","round":1,"unreported":[]}
        """)
        #expect(session.mode == .stopwatch)
        #expect(session.taskName == nil)
        #expect(session.elapsed(at: moment(5000)) == 4000)
    }

    @Test func aSessionOfTwoDaysKeepsWhatItBookedBefore() throws {
        let session = try session("""
        {"booked":3000,"counted":4000,"current":\(Self.stretch),"isOver":false,"isPaused":true,\
        "mode":{"stopwatch":{}},"phase":"focus","round":1,"taskName":"Report","unreported":[]}
        """)
        #expect(session.elapsed(at: moment(5000)) == 4000)
        #expect(session.stretch(at: moment(5000))?.seconds == 1000)
    }

    @Test(arguments: [
        ("shortBreak", "focus", 1, FocusSession.Phase.shortBreak, FocusSession.Ending.focus),
        ("longBreak", "focus", 4, .longBreak, .focus),
        ("waiting", "shortBreak", 2, .waiting, .shortBreak),
        ("waiting", "longBreak", 1, .waiting, .longBreak),
    ])
    func anEndNotYetReportedIsKept(
        phaseKey: String, endingKey: String, round: Int, phase: FocusSession.Phase, ending: FocusSession.Ending
    ) throws {
        var session = try session("""
        {"counted":0,"isOver":false,"isPaused":false,"mode":\(Self.lengths),"phase":"\(phaseKey)","round":\(round),\
        "unreported":[{"at":800001500,"ending":"\(endingKey)","stretch":\(Self.doneStretch)}]}
        """)
        #expect(session.phase == phase)
        #expect(session.round == round)
        let events = session.advance(to: moment(1500))
        #expect(events.map(\.ending) == [ending])
        #expect(events.map(\.at) == [moment(1500).date])
        #expect(events.map(\.stretch?.seconds) == [1500])
    }

    @Test func aTimerThatIsOverKeepsItsReport() throws {
        var session = try session("""
        {"counted":1500,"isOver":true,"isPaused":false,"mode":{"timer":{"minutes":25}},"phase":"focus","round":1,\
        "unreported":[{"at":800001500,"ending":"timer"}]}
        """)
        #expect(session.isOver)
        #expect(session.advance(to: moment(1600)).map(\.ending) == [.timer])
    }

    @Test func nothingIsForgottenInAnyModeAndState() throws {
        let sessions = modes.flatMap { mode in [nil, "Report"].flatMap { states(of: mode, taskName: $0) } }
        var values: [String: Set<String>] = [:]
        for session in sessions {
            let reopened = try JSONDecoder().decode(FocusSession.self, from: JSONEncoder().encode(session))
            #expect(reopened == session)
            for property in Mirror(reflecting: session).children {
                values[try #require(property.label), default: []].insert(String(describing: property.value))
            }
        }
        for (property, values) in values {
            #expect(values.count > 1, "\(property) never changes in these sessions")
        }
        #expect(Set(sessions.map(\.phase)) == [.focus, .shortBreak, .longBreak, .waiting])
    }

    private var modes: [FocusSession.Mode] {
        Array(sequence(state: FocusSession.Mode?.none) { mode in
            mode = switch mode {
            case nil: .pomodoro(FocusLengths(focus: 30, shortBreak: 6, longBreak: 20))
            case .pomodoro: .timer(minutes: 45)
            case .timer: .stopwatch
            case .stopwatch: nil
            }
            return mode
        })
    }

    private func states(of mode: FocusSession.Mode, taskName: String?) -> [FocusSession] {
        var session = FocusSession(mode, taskName: taskName, at: moment(0))
        var states = [session]
        func add(_ change: (inout FocusSession) -> Void) {
            change(&session)
            states.append(session)
        }
        add { _ = $0.advance(to: moment(300)) }
        add { $0.sleep(at: moment(600)) }
        add { $0.pause(at: moment(600)) }
        add { $0.resume(at: moment(90_000), inNewStretch: true) }
        var start = 91_200.0
        for _ in 1...FocusSession.rounds {
            add { $0.pause(at: moment(start + 60)) }
            add { $0.resume(at: moment(start + 60)) }
            add { _ = $0.advance(to: moment(start + 120)) }
            add { $0.sleep(at: moment(start + 1200)) }
            add { $0.startNextFocus(at: moment(start + 1200)) }
            add { _ = $0.advance(to: moment(start + 1200)) }
            start += 3000
        }
        return states
    }

    private func session(_ json: String) throws -> FocusSession {
        let whole = #"{"awakeTime":1060,"day":"2027-01-15","savedAt":800000060,"session":\#(json)}"#
        let saved = try JSONDecoder().decode(SavedFocusSession.self, from: Data(whole.utf8))
        #expect(saved.day == "2027-01-15")
        #expect(saved.savedAt == moment(60).date)
        #expect(saved.awakeTime == moment(60).awakeTime)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        #expect(String(decoding: try encoder.encode(saved), as: UTF8.self) == whole)
        return saved.session
    }

    private func moment(_ seconds: TimeInterval) -> NotchMoment {
        NotchMoment(date: Date(timeIntervalSinceReferenceDate: 800_000_000 + seconds), awakeTime: 1000 + seconds)
    }
}
