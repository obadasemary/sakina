struct ReciterNames: Sendable {
    private static let titles: Set<String> = [
        "sheikh", "shaikh", "sheik", "shaik", "shaykh", "sheykh", "shekh", "cheikh", "qari", "qaree", "kari", "imam",
        "dr", "شيخ", "الشيخ", "القاري", "قاري", "الامام", "الدكتور",
        "quran", "topic", "official", "القران", "الكريم",
    ]
    private static let articles: Set<String> = ["al", "el", "ash", "as"]

    private let owners: [String: Reciter.ID]
    private let longestAlias: Int

    init(_ reciters: [Reciter]) {
        var owners: [String: Reciter.ID] = [:]
        for reciter in reciters {
            for alias in reciter.aliases {
                owners[Self.withoutTitles(TrackWords.parts(of: alias).joined()).joined()] = reciter.id
            }
        }
        self.owners = owners
        longestAlias = owners.keys.map(\.count).max() ?? 0
    }

    func reciter(named words: [String]) -> Reciter.ID? {
        owners[Self.withoutTitles(words).joined()]
    }

    func mentioned(in words: [String]) -> Set<Reciter.ID> {
        let words = Self.withoutTitles(words)
        var found: Set<Reciter.ID> = []
        for start in words.indices {
            var name = ""
            for word in words[start...] {
                name += word
                guard name.count <= longestAlias else { break }
                if let owner = owners[name] { found.insert(owner) }
                if name.hasPrefix("و"), let owner = owners[String(name.dropFirst())] { found.insert(owner) }
            }
        }
        return found
    }

    private static func withoutTitles(_ words: some Collection<String>) -> [String] {
        let words = Array(words)
        return words.indices.filter { index in
            if titles.contains(words[index]) { return false }
            let next = index + 1
            return !(articles.contains(words[index]) && next < words.count && titles.contains(words[next]))
        }.map { words[$0] }
    }
}
