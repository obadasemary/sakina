import SakinaKit
import Testing

struct LinkCleanerTests {
    @Test(arguments: [
        ("https://a.com/p?utm_source=x&id=4&fbclid=9", "https://a.com/p?id=4", 2),
        ("https://a.com/p?utm_source=x", "https://a.com/p", 1),
        ("https://a.com/p?UTM_Source=x&b=%D8%B3+1&b=#s?utm_x=1", "https://a.com/p?b=%D8%B3+1&b=#s?utm_x=1", 1),
        ("https://youtu.be/abc?si=Q1&t=42", "https://youtu.be/abc?t=42", 1),
        ("https://www.youtube.com/watch?v=abc&feature=share", "https://www.youtube.com/watch?v=abc", 1),
        ("https://open.spotify.com/track/1?si=Q1", "https://open.spotify.com/track/1", 1),
        ("https://www.instagram.com/p/1/?igsh=Q1", "https://www.instagram.com/p/1/", 1),
        ("https://x.com/a/status/1?s=20&t=Q1", "https://x.com/a/status/1", 2),
        ("  https://a.com/?gclid=1\n", "https://a.com/", 1),
        ("https://twitter.com/a/status/1?s=20", "https://twitter.com/a/status/1", 1),
        ("https://mobile.twitter.com/a/status/1?t=Q1", "https://mobile.twitter.com/a/status/1", 1),
        ("HTTPS://WWW.YouTube.COM/watch?v=a&SI=Q1", "HTTPS://WWW.YouTube.COM/watch?v=a", 1),
        ("https://user:pw@youtube.com:443/watch?v=a&si=Q1", "https://user:pw@youtube.com:443/watch?v=a", 1),
        ("http://a.com?utm_source=x#s", "http://a.com#s", 1),
        ("https://a.com/p?utm_source=x#", "https://a.com/p#", 1),
        ("https://a.com/p?design=1&utm_source=x", "https://a.com/p?design=1", 1),
        ("https://a.com/p?a=1&&utm_source=x&utm_source=y&b", "https://a.com/p?a=1&&b", 2),
        ("https://a.com/p?utm_source=x&", "https://a.com/p", 1),
        ("https://a.com/p?q=1&\u{064E}&utm_source=x", "https://a.com/p?q=1&\u{064E}", 1),
        ("https://a.com/p?\u{064E}=1&utm_source=x", "https://a.com/p?\u{064E}=1", 1),
        ("https://a.com/p?id=4;b=1&utm_source=x", "https://a.com/p?id=4;b=1", 1),
        ("https://a.com/p?b=\\&utm_source=x#\\", "https://a.com/p?b=\\#\\", 1),
        ("https://a.com/p?q=signature&design=1&utm_source=x", "https://a.com/p?q=signature&design=1", 1),
    ])
    func removesTrackingOnly(link: String, clean: String, removed: Int) throws {
        let result = try #require(LinkCleaner.clean(link))
        #expect(Array(result.link.utf8) == Array(clean.utf8))
        #expect(result.removedCount == removed)
    }

    @Test
    func keepsTheTrimmedTextAsTheOriginal() {
        #expect(LinkCleaner.clean("  https://a.com/?gclid=1\n")?.original == "https://a.com/?gclid=1")
    }

    @Test(arguments: [
        "https://a.com/p?id=4", "https://a.com/?si=1", "https://notyoutube.com/?si=1", "https://x.com/search?q=a&t=1",
        "https://www.amazon.com/dp/1?tag=shop-20", "see https://a.com/?utm_source=x", "ftp://a.com/?utm_source=x",
        "https://a.com/?utm_source=x https://b.com", "mailto:a@b.com?utm_source=x", "",
        "https://b.s3.amazonaws.com/f?utm_source=x&X-Amz-Signature=1", "https://a.com/f?sig=1&utm_source=x",
        "https://a.com/f?Signature=1&utm_source=x", "https://a.com/f?X-Goog-Signature=1&utm_source=x",
        "https://a.com/f?utm_source=x&hmac=1", "https://youtube.com@a.com/?si=1", "https://a.com/youtube.com?si=1",
        "https://x.com/search?q=/status/&t=1", "https://open.spotify.com/track/1?feature=share",
        "https://www.instagram.com/p/1/?si=1", "https://a.com/?utm=1", "https:///p?utm_source=x",
        "https://a.com/p#s?utm_source=x", "https://a.com/p?",
        #"https://evil.com\@youtube.com/w?si=1&a=2"#, #"https://evil.com\.youtube.com/?si=1"#,
        #"https://a.com\b?utm_source=x"#, "https://a.com/p?utm_source=x;id=4", "https://a.com/p?utm_source;id=4&b=1",
        "https://youtu.be/abc?si=Q1;t=42", "https://a.com/f?x-oss-signature=1&utm_source=x",
        "https://a.com/f?utm_source=x&q-signature=1", "https://a.com/f?X-Signature-V2=1&utm_source=x",
        "https://a.com/f?%73ig=1&utm_source=x", "https://a.com/f?X-Amz-%53ignature=1&utm_source=x",
        "\u{200F}https://a.com/?utm_source=x",
    ])
    func leavesTheRestAlone(text: String) {
        #expect(LinkCleaner.clean(text) == nil)
    }

    @Test(arguments: LinkCleaner.trackingNames)
    func removesEveryListedName(name: String) {
        #expect(LinkCleaner.clean("https://a.com/?id=1&\(name)=2")?.link == "https://a.com/?id=1")
    }

    @Test
    func listsTheNamesRemovedOnAnySite() {
        #expect(
            LinkCleaner.trackingNames == [
                "fbclid", "gclid", "gbraid", "wbraid", "dclid", "msclkid", "yclid", "ttclid", "twclid", "igshid",
                "mc_cid", "mc_eid", "_hsenc", "_hsmi", "mkt_tok",
            ])
    }

    @Test(arguments: [
        "https://a.com", "HTTP://a.com/p?id=4", "  https://a.com/p#s\n", "https://[::1]:8080/p",
        "https://user@a.com:80", #"https://a.com\b"#, "https://a.com/f?x-oss-signature=1",
    ])
    func recognisesALink(text: String) {
        #expect(LinkCleaner.isLink(text))
    }

    @Test(arguments: [
        "", "a.com", "see https://a.com", "https://a.com https://b.com", "https://a.com/a\tb", "ftp://a.com",
        "mailto:a@b.com", "https://", "https:///p", "https://user@/p", "https://:80/p", "https:a.com",
    ])
    func rejectsWhatIsNotOneLink(text: String) {
        #expect(!LinkCleaner.isLink(text))
    }

    @Test
    func aLinkMayHoldUpTo8192Bytes() throws {
        let start = "https://a.com/?utm_source=x&b="
        let longest = start + String(repeating: "س", count: (8_192 - start.utf8.count) / 2)
        #expect(longest.utf8.count == 8_192)
        #expect(LinkCleaner.isLink(" \(longest)\n"))
        let cleaned = try #require(LinkCleaner.clean(longest))
        #expect(cleaned.removedCount == 1)
        #expect(!LinkCleaner.isLink(longest + "a"))
        #expect(LinkCleaner.clean(longest + "a") == nil)
    }

    @Test(arguments: [
        ("https://a.com/?a", "\u{0301}\u{0316}", "=1"), ("https://a", "\u{0301}\u{0316}", "?utm_source=x"),
        ("https://x.com/", "🇪🇬", "?s=20"), ("https://a.com/?utm_source=x", "&", ""),
        ("https://a.com/?utm_source=x", "=", ""), ("https://", "@", "a.com?utm_source=x"),
    ], [199_000, 8_192])
    func hostileLinksAreCheckedInTime(shape: (start: String, part: String, end: String), bytes: Int) {
        let room = bytes - shape.start.utf8.count - shape.end.utf8.count
        let padding = String(repeating: "a", count: room % shape.part.utf8.count)
        let link = shape.start + hostileText(shape.part, bytes: room) + padding + shape.end
        #expect(link.utf8.count == bytes)
        #expect(finishesInTime { _ = LinkCleaner.clean(link) })
    }
}
