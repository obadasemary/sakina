public struct TasbeehChoice: Equatable, Sendable {
    public var phrase: String
    public var target: TasbeehTarget

    public init(savedPhrase: String, target: TasbeehTarget) {
        let phrases = AdhkarLibrary.tasbeehPhrases
        phrase = phrases.contains(savedPhrase) ? savedPhrase : phrases.first ?? ""
        self.target = target
    }
}

extension WorshipStore {
    public func tasbeeh(on day: WorshipDay, target: TasbeehTarget) -> Tasbeeh {
        var tasbeeh = summary(of: day).tasbeeh
        tasbeeh.target = target
        return tasbeeh
    }

    public func changeTasbeeh(on day: WorshipDay, target: TasbeehTarget, _ change: (inout Tasbeeh) -> Void) {
        let before = tasbeeh(on: day, target: target)
        var after = before
        change(&after)
        guard after != before else { return }
        setTasbeeh(after, on: day)
    }

    public func chooseTasbeeh(_ new: TasbeehChoice, over old: TasbeehChoice, on day: WorshipDay) -> Bool {
        guard new != old else { return false }
        changeTasbeeh(on: day, target: new.target) { $0.reset() }
        return true
    }
}
