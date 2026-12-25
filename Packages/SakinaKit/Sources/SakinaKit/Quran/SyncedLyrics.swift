import Foundation

public struct SyncedLyrics: Equatable, Sendable {
    public struct Line: Equatable, Sendable {
        public let start: TimeInterval
        public let text: String
    }

    fileprivate let all: [Line]

    public init?(lrc: String) {
        var offset: TimeInterval = 0
        var stamped: [Line] = []
        for row in lrc.split(whereSeparator: \.isNewline) {
            var rest = row.drop(while: \.isWhitespace)
            if let tag = rest.prefixMatch(of: /\[offset:\s*([+-]?\d+)\s*\]/.ignoresCase()) {
                offset = (Double(tag.1) ?? 0) / 1000
                continue
            }
            var starts: [TimeInterval] = []
            while let stamp = rest.prefixMatch(of: /\[(\d+):(\d{1,2}(?:\.\d+)?)\]/) {
                starts.append((Double(stamp.1) ?? 0) * 60 + (Double(stamp.2) ?? 0))
                rest = rest[stamp.range.upperBound...]
            }
            let text = rest.trimmingCharacters(in: .whitespaces)
            stamped += starts.map { Line(start: $0, text: text) }
        }
        guard stamped.contains(where: { !$0.text.isEmpty }) else { return nil }
        all = stamped
            .map { Line(start: max($0.start - offset, 0), text: $0.text) }
            .sorted { $0.start < $1.start }
    }

    public func lines(at time: TimeInterval) -> (current: Line?, next: Line?) {
        let current = all.last { $0.start <= time }
        let next = all.first { $0.start > time && !$0.text.isEmpty }
        return (current?.text.isEmpty == false ? current : nil, next)
    }

    public func nextChange(after time: TimeInterval) -> TimeInterval? {
        all.first { $0.start > time }?.start
    }
}

public enum TrackLyrics: Equatable, Sendable {
    case synced(SyncedLyrics), plain(String)
}

public enum LRCLIB {
    private struct Record: Decodable {
        let duration: Double?
        let instrumental: Bool?
        let syncedLyrics: String?
        let plainLyrics: String?

        var lyrics: TrackLyrics? {
            guard instrumental != true else { return nil }
            if let synced = syncedLyrics.flatMap(SyncedLyrics.init(lrc:)) { return .synced(synced) }
            guard let plain = plainLyrics, !plain.allSatisfy(\.isWhitespace) else { return nil }
            return .plain(plain)
        }

        var lines: [String] {
            let synced = syncedLyrics.flatMap(SyncedLyrics.init(lrc:))?.all.map(\.text)
                ?? rows(of: syncedLyrics)
            return synced + rows(of: plainLyrics)
        }

        func distance(from track: TrackInfo) -> TimeInterval? {
            guard let duration else { return nil }
            let distance = abs(duration - track.length)
            return distance <= LRCLIB.lengthLimit ? distance : nil
        }

        private func rows(of text: String?) -> [String] {
            text?.split(whereSeparator: \.isNewline).map { String($0) } ?? []
        }
    }

    private static let lengthLimit: TimeInterval = 2
    private static let defaultWait: TimeInterval = 60

    public static func getRequest(for track: TrackInfo, version: String) -> URLRequest {
        var values = [("track_name", track.title), ("artist_name", track.artist)]
        if !track.album.isEmpty { values.append(("album_name", track.album)) }
        let duration = track.length.rounded()
        if (1...3600).contains(duration) { values.append(("duration", String(Int(duration)))) }
        return request("get", values, version: version)
    }

    public static func searchRequest(for track: TrackInfo, version: String) -> URLRequest {
        request("search", [("track_name", track.title), ("artist_name", track.artist)], version: version)
    }

    public static func lyrics(fromGet data: Data, track: TrackInfo, quranGuard: QuranTextGuard) -> TrackLyrics? {
        let record = try? JSONDecoder().decode(Record.self, from: data)
        return lyrics(of: record.map { [$0] } ?? [], track: track, quranGuard: quranGuard)
    }

    public static func lyrics(fromSearch data: Data, track: TrackInfo, quranGuard: QuranTextGuard) -> TrackLyrics? {
        let records = try? JSONDecoder().decode([Record].self, from: data)
        return lyrics(of: records ?? [], track: track, quranGuard: quranGuard)
    }

    public static func retryDate(status: Int, retryAfter: String?, now: Date) -> Date? {
        guard status == 429 || status == 503 else { return nil }
        let value = retryAfter?.trimmingCharacters(in: .whitespaces) ?? ""
        if let seconds = Int(value), seconds >= 0 { return now + TimeInterval(seconds) }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "GMT")
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        guard let date = formatter.date(from: value) else { return now + defaultWait }
        return max(date, now)
    }

    private static func lyrics(of records: [Record], track: TrackInfo, quranGuard: QuranTextGuard) -> TrackLyrics? {
        let candidates = records.compactMap { record -> (record: Record, lyrics: TrackLyrics, rank: (Double, Int))? in
            guard let distance = record.distance(from: track), let lyrics = record.lyrics else { return nil }
            if case .synced = lyrics { return (record, lyrics, (distance, 0)) }
            return (record, lyrics, (distance, 1))
        }
        guard let best = candidates.min(by: { $0.rank < $1.rank }),
              !quranGuard.containsQuran(best.record.lines)
        else { return nil }
        return best.lyrics
    }

    private static func request(_ endpoint: String, _ values: [(String, String)], version: String) -> URLRequest {
        let unreserved = CharacterSet(
            charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"
        )
        var components = URLComponents()
        components.scheme = "https"
        components.host = "lrclib.net"
        components.path = "/api/\(endpoint)"
        components.percentEncodedQueryItems = values.map { name, value in
            URLQueryItem(name: name, value: value.addingPercentEncoding(withAllowedCharacters: unreserved))
        }
        var request = URLRequest(url: components.url!)
        request.setValue("Sakina v\(version) (https://github.com/obadasemary/sakina)", forHTTPHeaderField: "User-Agent")
        return request
    }
}
