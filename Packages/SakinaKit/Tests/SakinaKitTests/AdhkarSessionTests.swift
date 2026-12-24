import SakinaKit
import Testing

struct AdhkarSessionTests {
    private let steps = [
        DhikrStep(id: "a", text: "a", count: 1),
        DhikrStep(id: "b", text: "b", count: 3),
        DhikrStep(id: "c", text: "c", count: 2),
    ]

    @Test func opensOnTheFirstUnfinishedStep() {
        #expect(AdhkarSession(steps: steps, counts: [:]).index == 0)
        #expect(AdhkarSession(steps: steps, counts: ["a": 1, "b": 2]).index == 1)
        #expect(AdhkarSession(steps: steps, counts: ["a": 1, "c": 2]).index == 1)
        let finished = AdhkarSession(steps: steps, counts: ["a": 1, "b": 3, "c": 2])
        #expect(finished.index == 2)
        #expect(finished.isComplete)
    }

    @Test func tapFillsTheStepOnce() {
        var session = AdhkarSession(steps: steps, counts: ["a": 1])
        let results = (1...3).map { _ in session.tap() }
        #expect(results == [false, false, true])
        #expect(session.counts["b"] == 3)
        #expect(session.isCurrentFull)
        #expect(session.index == 1)
        #expect(!session.isComplete)
    }

    @Test func tapsOnAFullStepDoNothing() {
        var session = AdhkarSession(steps: steps, counts: [:])
        let filled = session.tap()
        #expect(filled)
        let full = session
        let extra = (1...2).map { _ in session.tap() }
        #expect(extra == [false, false])
        #expect(session == full)
        session.forward()
        #expect(session.current?.id == "b")
        #expect(session.counts["b", default: 0] == 0)
    }

    @Test func forwardStopsAtTheEndAndBackAtTheStart() {
        var session = AdhkarSession(steps: steps, counts: [:])
        session.back()
        #expect(session.index == 0)
        for _ in 1...5 { session.forward() }
        #expect(session.index == 2)
        #expect(session.current?.id == "c")
        session.back()
        #expect(session.index == 1)
    }

    @Test func countsForRemovedStepsAreIgnored() {
        let session = AdhkarSession(steps: steps, counts: ["gone": 7, "a": -4])
        #expect(session.counts["gone"] == nil)
        #expect(session.counts["a", default: 0] == 0)
        #expect(session.index == 0)
        #expect(!session.isComplete)
    }

    @Test func aLoweredCountMakesTheStepFull() {
        var session = AdhkarSession(steps: steps, counts: ["a": 1, "b": 5])
        #expect(session.counts["b"] == 3)
        #expect(session.index == 2)
        session.back()
        #expect(session.isCurrentFull)
        let filled = session.tap()
        #expect(!filled)
    }

    @Test func anEmptySetHasNoCurrentStep() {
        var session = AdhkarSession(steps: [], counts: ["a": 1])
        #expect(session.current == nil)
        #expect(!session.isCurrentFull)
        #expect(!session.isComplete)
        let filled = session.tap()
        #expect(!filled)
        session.forward()
        session.back()
        #expect(session.index == 0)
        #expect(session.counts.isEmpty)
    }
}
