import Foundation

public struct VerseTimeline: Equatable, Sendable {
    public enum Line: Equatable, Sendable {
        case surahName, basmalah, verse(Int)
    }

    private let entries: [TimedVerse]

    public init?(reciter: Reciter.ID, surah: Int, audioLength: TimeInterval) {
        guard let entries = Recitations.timing(reciter: reciter, surah: surah),
              let length = Recitations.reciters.first(where: { $0.id == reciter })?.length(ofSurah: surah),
              abs(audioLength - length) <= 1
        else { return nil }
        self.init(entries: entries)
    }

    public init(entries: [TimedVerse]) {
        self.entries = entries
    }

    public func line(at time: TimeInterval) -> Line {
        guard let index = index(at: time) else { return .surahName }
        switch entries[index].verse {
        case ..<0: return .surahName
        case 0: return .basmalah
        case let number: return .verse(number)
        }
    }

    public func progress(at time: TimeInterval) -> Double {
        guard let index = index(at: time) else { return 0 }
        let entry = entries[index]
        return min((time - entry.start) / (entry.end - entry.start), 1)
    }

    public func nextChange(after time: TimeInterval) -> TimeInterval? {
        let next = index(at: time).map { $0 + 1 } ?? 0
        return next < entries.count ? entries[next].start : nil
    }

    public func startOfPreviousVerse(at time: TimeInterval) -> TimeInterval {
        guard let index = index(at: time) else { return 0 }
        if time - entries[index].start > 3 { return entries[index].start }
        return index > 0 ? entries[index - 1].start : 0
    }

    public func startOfNextVerse(at time: TimeInterval) -> TimeInterval? {
        nextChange(after: time)
    }

    public func text(of line: Line, surah: Int, in text: QuranText) -> String? {
        switch line {
        case .surahName:
            nil
        case .basmalah:
            text.basmalah(of: surah)
        case .verse(let number):
            entries.contains { $0.verse == 0 }
                ? text.verseWithoutBasmalah(number, of: surah)
                : text.verse(number, of: surah)
        }
    }

    private func index(at time: TimeInterval) -> Int? {
        var low = 0
        var high = entries.count
        while low < high {
            let middle = (low + high) / 2
            if entries[middle].start <= time {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? low - 1 : nil
    }
}
