import Foundation

public struct CleanedLink: Equatable, Sendable {
    public let link: String
    public let original: String
    public let removedCount: Int
}

public enum LinkCleaner {
    public static let trackingNames = [
        "fbclid", "gclid", "gbraid", "wbraid", "dclid", "msclkid", "yclid", "ttclid", "twclid", "igshid",
        "mc_cid", "mc_eid", "_hsenc", "_hsmi", "mkt_tok",
    ]

    private static let trackingPrefix = "utm_"
    private static let signatureNames: Set<String> = ["sig", "hmac"]
    private static let longestLink = 8_192

    public static func isLink(_ text: String) -> Bool {
        parse(text) != nil
    }

    public static func clean(_ text: String) -> CleanedLink? {
        guard let link = parse(text), let query = link.query, !link.base.utf8.contains(UInt8(ascii: "\\"))
        else { return nil }
        let parameters = split(query, at: "&")
        let names = parameters.map { String(split($0[...], at: "=")[0]).lowercased() }
        let plainNames = names.map { $0.removingPercentEncoding?.lowercased() ?? $0 }
        guard !plainNames.contains(where: { $0.contains("signature") || signatureNames.contains($0) }) else { return nil }

        let siteNames = siteNames(host: link.host, path: link.path)
        func isTracking(_ name: String) -> Bool {
            name.hasPrefix(trackingPrefix) || trackingNames.contains(name) || siteNames.contains(name)
        }
        let removed = zip(parameters, names).filter { isTracking($1) }.map(\.0)
        let kept = zip(parameters, names).filter { !isTracking($1) }.map(\.0)
        guard !removed.isEmpty, !removed.contains(where: { $0.utf8.contains(UInt8(ascii: ";")) }) else { return nil }

        let newQuery = kept.allSatisfy(\.isEmpty) ? "" : "?" + kept.joined(separator: "&")
        return CleanedLink(
            link: String(link.base) + newQuery + String(link.fragment),
            original: link.text,
            removedCount: removed.count
        )
    }

    private struct Link {
        let text: String
        let base: Substring
        let query: Substring?
        let fragment: Substring
        let host: String
        let path: Substring
    }

    private static func parse(_ text: String) -> Link? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= longestLink, !text.unicodeScalars.contains(where: \.properties.isWhitespace)
        else { return nil }

        let fragmentStart = text.unicodeScalars.firstIndex(of: "#") ?? text.endIndex
        let beforeFragment = text[..<fragmentStart]
        let queryStart = beforeFragment.unicodeScalars.firstIndex(of: "?")
        let base = beforeFragment[..<(queryStart ?? fragmentStart)]
        let query = queryStart.map { beforeFragment[beforeFragment.unicodeScalars.index(after: $0)...] }

        guard let colon = base.unicodeScalars.firstIndex(of: ":"),
            ["http", "https"].contains(base[..<colon].lowercased())
        else { return nil }
        let afterScheme = base[colon...]
        guard afterScheme.hasPrefix("://") else { return nil }
        let rest = afterScheme.dropFirst(3)
        let pathStart = rest.unicodeScalars.firstIndex(of: "/") ?? rest.endIndex
        let host = host(of: rest[..<pathStart])
        guard !host.isEmpty else { return nil }

        return Link(
            text: text, base: base, query: query, fragment: text[fragmentStart...], host: host,
            path: rest[pathStart...])
    }

    private static func host(of authority: Substring) -> String {
        let hostAndPort = split(authority, at: "@").last ?? authority
        if hostAndPort.hasPrefix("["), let end = hostAndPort.firstIndex(of: "]") {
            return hostAndPort[...end].lowercased()
        }
        return split(hostAndPort, at: ":")[0].lowercased()
    }

    private static func siteNames(host: String, path: Substring) -> Set<String> {
        func isOn(_ site: String) -> Bool {
            host == site || host.hasSuffix("." + site)
        }
        if isOn("youtube.com") || isOn("youtu.be") { return ["si", "feature"] }
        if isOn("spotify.com") { return ["si"] }
        if isOn("instagram.com") { return ["igsh"] }
        if isOn("x.com") || isOn("twitter.com"), path.contains("/status/") { return ["s", "t"] }
        return []
    }

    private static func split(_ text: Substring, at separator: Unicode.Scalar) -> [Substring] {
        text.unicodeScalars
            .split(separator: separator, omittingEmptySubsequences: false)
            .map { Substring($0) }
    }
}
