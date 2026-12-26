import Foundation

public struct FocusLengths: Codable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case focus, shortBreak, longBreak
    }

    public var focus: Int
    public var shortBreak: Int
    public var longBreak: Int

    public init(focus: Int = 25, shortBreak: Int = 5, longBreak: Int = 15) {
        self.focus = focus
        self.shortBreak = shortBreak
        self.longBreak = longBreak
    }
}

public struct FocusSession: Codable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case mode, taskName, phase, round, isPaused, isOver
        case current, counted, booked, countingFrom, timerEnd, timerLeft, unreported
    }

    public enum Mode: Codable, Equatable, Sendable {
        private enum CodingKeys: String, CodingKey {
            case pomodoro, timer, stopwatch
        }

        private enum PomodoroCodingKeys: String, CodingKey {
            case _0 = "lengths"
        }

        private enum TimerCodingKeys: String, CodingKey {
            case minutes
        }

        case pomodoro(FocusLengths)
        case timer(minutes: Int)
        case stopwatch
    }

    public enum Phase: String, Codable, Sendable {
        case focus, shortBreak, longBreak, waiting
    }

    public enum Ending: String, Codable, Sendable {
        case focus, shortBreak, longBreak, timer
    }

    public struct Stretch: Codable, Equatable, Sendable {
        private enum CodingKeys: String, CodingKey {
            case id, startedAt, taskName, seconds
        }

        public let id: UUID
        public let startedAt: Date
        public let taskName: String?
        public internal(set) var seconds: Int
    }

    public struct Event: Codable, Equatable, Sendable {
        private enum CodingKeys: String, CodingKey {
            case ending, at, stretch
        }

        static let longestDelay: TimeInterval = 600

        public let ending: Ending
        public let at: Date
        public let stretch: Stretch?

        public init(ending: Ending, at: Date, stretch: Stretch?) {
            self.ending = ending
            self.at = at
            self.stretch = stretch
        }
    }

    private struct Mark: Codable, Equatable {
        private enum CodingKeys: String, CodingKey {
            case date, awakeTime
        }

        let date: Date
        let awakeTime: TimeInterval
    }

    public static let rounds = 4

    public let mode: Mode
    public let taskName: String?
    public private(set) var phase: Phase
    public private(set) var round: Int
    public private(set) var isPaused: Bool
    public private(set) var isOver: Bool

    private var current: Stretch?
    private var counted: TimeInterval
    private var booked: Int?
    private var countingFrom: Mark?
    private var timerEnd: Date?
    private var timerLeft: TimeInterval?
    private var unreported: [Event]

    public init(_ mode: Mode, taskName: String? = nil, at now: NotchMoment) {
        self.mode = mode
        self.taskName = taskName
        phase = .focus
        round = 1
        isPaused = false
        isOver = false
        counted = 0
        unreported = []
        if case .timer(let minutes) = mode {
            timerEnd = now.date.addingTimeInterval(TimeInterval(minutes * 60))
        }
        startFocus(at: now)
    }

    public func stretch(at now: NotchMoment) -> Stretch? {
        guard var stretch = current else { return nil }
        stretch.seconds = Int(elapsed(at: now)) - (booked ?? 0)
        return stretch
    }

    public func remaining(at now: NotchMoment) -> TimeInterval? {
        switch mode {
        case .pomodoro:
            phaseLength.map { $0 - elapsed(at: now) }
        case .timer:
            timerLeft ?? timerRemaining(at: now)
        case .stopwatch:
            nil
        }
    }

    public func elapsed(at now: NotchMoment) -> TimeInterval {
        min(countedSeconds(until: now), phaseLength ?? .infinity)
    }

    public func nextChange(at now: NotchMoment) -> TimeInterval? {
        isPaused || isOver ? nil : remaining(at: now)
    }

    public mutating func pause(at now: NotchMoment) {
        endPhases(until: now)
        guard isRunning else { return }
        if timerEnd != nil { timerLeft = timerRemaining(at: now) }
        counted = elapsed(at: now)
        countingFrom = nil
        timerEnd = nil
        isPaused = true
    }

    public mutating func resume(at now: NotchMoment, inNewStretch: Bool = false) {
        guard isPaused else { return }
        if inNewStretch, current != nil {
            booked = Int(elapsed(at: now))
            current = newStretch(at: now)
        }
        countingFrom = Mark(date: now.date, awakeTime: now.awakeTime)
        timerEnd = timerLeft.map(now.date.addingTimeInterval)
        timerLeft = nil
        isPaused = false
    }

    public mutating func startNextFocus(at now: NotchMoment) {
        endPhases(until: now)
        guard phase == .waiting else { return }
        startFocus(at: now)
    }

    public mutating func sleep(at now: NotchMoment) {
        guard case .timer = mode else { return pause(at: now) }
        endPhases(until: now)
        guard isRunning else { return }
        counted = elapsed(at: now)
        countingFrom = nil
    }

    public mutating func advance(to now: NotchMoment) -> [Event] {
        endPhases(until: now)
        if isRunning {
            counted = elapsed(at: now)
            countingFrom = Mark(date: now.date, awakeTime: now.awakeTime)
        }
        defer { unreported = [] }
        return unreported
    }

    public var isRunning: Bool {
        !isPaused && !isOver && phase != .waiting
    }

    public var phaseLength: TimeInterval? {
        let minutes: Int? = switch (mode, phase) {
        case (.timer(let minutes), _): minutes
        case (.pomodoro(let lengths), .focus): lengths.focus
        case (.pomodoro(let lengths), .shortBreak): lengths.shortBreak
        case (.pomodoro(let lengths), .longBreak): lengths.longBreak
        case (.pomodoro, .waiting), (.stopwatch, _): nil
        }
        return minutes.map { TimeInterval($0 * 60) }
    }

    private func timerRemaining(at now: NotchMoment) -> TimeInterval {
        guard let timerEnd, let phaseLength else { return 0 }
        return max(0, min(timerEnd.timeIntervalSince(now.date), phaseLength - elapsed(at: now)))
    }

    private func awakeSeconds(until now: NotchMoment) -> TimeInterval {
        countingFrom.map { max(0, now.awakeTime - $0.awakeTime) } ?? 0
    }

    private func countedSeconds(until now: NotchMoment) -> TimeInterval {
        let awake = awakeSeconds(until: now)
        guard let countingFrom, let timerEnd, timerEnd < now.date else { return counted + awake }
        let passed = max(awake, now.date.timeIntervalSince(countingFrom.date))
        let late = now.date.timeIntervalSince(timerEnd)
        return counted + max(0, min(awake, passed - late))
    }

    private mutating func startFocus(at now: NotchMoment) {
        phase = .focus
        current = newStretch(at: now)
        counted = 0
        booked = nil
        countingFrom = Mark(date: now.date, awakeTime: now.awakeTime)
    }

    private func newStretch(at now: NotchMoment) -> Stretch {
        Stretch(id: UUID(), startedAt: now.date, taskName: taskName, seconds: 0)
    }

    private mutating func endPhases(until now: NotchMoment) {
        if let timerEnd {
            return endTimer(ifReached: timerEnd, at: now)
        }
        while isRunning, let phaseLength {
            let late = counted + awakeSeconds(until: now) - phaseLength
            guard late >= 0 else { return }
            endPhase(at: Mark(date: now.date.addingTimeInterval(-late), awakeTime: now.awakeTime - late))
        }
    }

    private mutating func endTimer(ifReached end: Date, at now: NotchMoment) {
        guard let phaseLength else { return }
        let lateByDate = now.date.timeIntervalSince(end)
        let lateByLength = counted + awakeSeconds(until: now) - phaseLength
        guard max(lateByDate, lateByLength) >= 0 else { return }
        counted = elapsed(at: now)
        report(.timer, at: lateByDate >= lateByLength ? end : now.date.addingTimeInterval(-lateByLength))
        countingFrom = nil
        timerEnd = nil
        isOver = true
    }

    private mutating func endPhase(at end: Mark) {
        counted = phaseLength ?? 0
        switch phase {
        case .focus:
            report(.focus, at: end.date)
            phase = round == Self.rounds ? .longBreak : .shortBreak
            countingFrom = end
        case .shortBreak, .longBreak:
            report(phase == .longBreak ? .longBreak : .shortBreak, at: end.date)
            phase = .waiting
            round = round % Self.rounds + 1
            countingFrom = nil
        case .waiting:
            break
        }
        counted = 0
    }

    private mutating func report(_ ending: Ending, at date: Date) {
        current?.seconds = Int(counted.rounded()) - (booked ?? 0)
        unreported.append(Event(ending: ending, at: date, stretch: current))
        current = nil
    }
}

extension FocusSession? {
    public func isJustAfter(_ event: FocusSession.Event) -> Bool {
        switch event.ending {
        case .focus: self?.phase == .shortBreak || self?.phase == .longBreak
        case .shortBreak, .longBreak: self?.phase == .waiting
        case .timer: self?.isOver ?? true
        }
    }
}
