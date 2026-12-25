import Foundation

public struct TrackInfo: Hashable, Sendable {
    public var title, artist, album: String
    public var length: TimeInterval

    public init(title: String, artist: String, album: String, length: TimeInterval) {
        self.title = title
        self.artist = artist
        self.album = album
        self.length = length
    }
}

public enum TrackKind: Equatable, Sendable {
    case song, unknownRecitation, recitation(reciter: Reciter.ID, surah: Int)
}

public struct RecitationMatcher: Sendable {
    private static let surahWords: Set<String> = [
        "surah", "sura", "surat", "surath", "surate", "soorah", "soora", "soorat", "sorah", "sorat", "sourate",
        "sourat", "sourah", "soura", "suratul", "suratun", "suratur", "suratus", "suratush", "suratut", "suratuz",
        "suratud", "سوره", "السوره", "سورت",
    ]
    private static let surahWordsAfterTheName: Set<String> = ["suresi", "surasi"]
    private static let germanSurahWord = "sure"
    private static let quranWords: Set<String> = [
        "quran", "alquran", "quraan", "qoran", "koran", "coran", "kuran", "mushaf", "القران", "قران", "المصحف", "مصحف",
        "suras", "surahs", "sourates", "suren", "sureler", "سور", "سورتي", "سورتا", "سورتان",
        "tilawah", "tilawat", "tilawa", "تلاوه", "التلاوه", "تلاوات", "murattal", "mujawwad", "المرتل", "المجود",
        "juz", "juzz", "djuz", "hizb", "ayatul", "kursi", "الكرسي", "ruqyah", "ruqya", "الرقيه",
        "tarawih", "taraweeh", "التراويح", "تراويح",
    ]
    private static let otherRecordingWords: Set<String> = [
        "live", "tarawih", "taraweeh", "tahajjud", "التراويح", "تراويح", "التهجد", "مباشر",
        "translation", "translated", "traduction", "mealli", "ترجمه", "مترجم", "مترجمه",
        "warsh", "warch", "ورش", "qalun", "qaloon", "qaloun", "قالون", "duri", "doori", "الدوري",
        "susi", "soosi", "السوسي", "shubah", "شعبه", "khalaf", "خلف",
    ]
    private static let partWords: Set<String> = [
        "part", "parts", "pt", "partie", "teil", "juz", "juzz", "djuz", "hizb", "page", "pages",
        "ayah", "ayat", "aya", "ayet", "ayahs", "verse", "verses", "verset", "versets", "vers",
        "جزء", "الجزء", "حزب", "الحزب", "ربع", "ايه", "الايه", "ايات", "الايات", "من",
    ]
    private static let numberLabels: Set<String> = ["no", "nr", "number", "numero", "رقم"]

    private struct Reading {
        var isRecitation = false
        var surahs: Set<Int> = []
    }

    private let reciters: [Reciter.ID: Reciter]
    private let reciterNames: ReciterNames
    private let surahNames = SurahNames()

    public init(reciters: [Reciter]) {
        self.reciters = Dictionary(uniqueKeysWithValues: reciters.map { ($0.id, $0) })
        reciterNames = ReciterNames(reciters)
    }

    public func kind(of track: TrackInfo) -> TrackKind {
        let title = TrackWords.parts(of: track.title)
        let artist = TrackWords.parts(of: track.artist)
        let album = TrackWords.parts(of: track.album)
        let release = Set((title + album).joined())

        let mentioned = (title + artist + album).reduce(into: Set<Reciter.ID>()) {
            $0.formUnion(reciterNames.mentioned(in: $1))
        }
        let reading = read(title, byKnownReciter: !mentioned.isEmpty)
        guard reading.isRecitation || !mentioned.isEmpty
            || !Self.quranWords.isDisjoint(with: release.union(artist.joined()))
            || !Self.surahWords.isDisjoint(with: album.joined())
        else { return .song }

        let credited = Set(artist.compactMap(reciterNames.reciter(named:)))
        guard mentioned.count == 1, credited == mentioned,
              let reciter = credited.first.flatMap({ reciters[$0] }),
              Self.otherRecordingWords.isDisjoint(with: release)
        else { return .unknownRecitation }

        let fitting = reading.surahs.filter { reciter.isLength(track.length, ofSurah: $0) }
        guard fitting.count == 1, let surah = fitting.first else { return .unknownRecitation }
        return .recitation(reciter: reciter.id, surah: surah)
    }

    private func read(_ parts: [[String]], byKnownReciter: Bool) -> Reading {
        let words = Array(parts.joined())
        let numbers = words.compactMap(Int.init)
        let isPart = !Self.partWords.isDisjoint(with: words)

        var reading = Reading()
        for index in words.indices {
            let surahs = surahs(besideWordAt: index, in: words)
            reading.surahs.formUnion(surahs)
            if Self.surahWords.contains(words[index]) || Self.surahWordsAfterTheName.contains(words[index])
                || !surahs.isEmpty {
                reading.isRecitation = true
            }
        }

        if reading.surahs.isEmpty {
            let number = words.first.flatMap(surahOfTrackNumber)
            let named = parts.reduce(into: Set<Int>()) {
                $0.formUnion(surahNames.surahs(named: $1.filter { Int($0) == nil }))
            }
            if number != nil, !named.isEmpty { reading.isRecitation = true }
            if !named.isEmpty {
                reading.surahs = byKnownReciter ? named : []
            } else if let number, !isPart, numbers.count == 1,
                      surahNames.surahs(anywhereIn: words).isSubset(of: [number]) {
                reading.surahs = [number]
            }
        }

        if reading.surahs.count > 1, isPart || !numbers.isEmpty { reading.surahs = [] }
        return reading
    }

    private func surahs(besideWordAt index: Int, in words: [String]) -> Set<Int> {
        let before = words[..<index]
        var after = words[(index + 1)...]
        if Self.surahWordsAfterTheName.contains(words[index]) {
            return surahNames.surahs(endingWith: before)
        }
        let isGerman = words[index] == Self.germanSurahWord && index == 0
        guard isGerman || Self.surahWords.contains(words[index]) else { return [] }

        if let label = after.first, Self.numberLabels.contains(label) { after = after.dropFirst() }
        let number = after.first.flatMap(Int.init).flatMap(Self.surah)
        if number != nil { after = after.dropFirst() }
        let named = surahNames.surahs(startingWith: after)
        if let number {
            return named.isEmpty || named.contains(number) ? [number] : named
        }
        return named.isEmpty && !isGerman ? surahNames.surahs(endingWith: before) : named
    }

    private func surahOfTrackNumber(_ word: String) -> Int? {
        word.count == 3 ? Int(word).flatMap(Self.surah) : nil
    }

    private static func surah(_ number: Int) -> Int? {
        (1...114).contains(number) ? number : nil
    }
}
