import Foundation
import Testing

@testable import SakinaKit

struct ClipboardHistoryTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func item(
        _ content: ClipboardContent, originalLink: String? = nil, after seconds: TimeInterval = 0
    ) -> ClipboardItem {
        ClipboardItem(
            content: content, originalLink: originalLink, appName: "Safari",
            copiedAt: start.addingTimeInterval(seconds))
    }

    private func image(_ byte: UInt8, bytes: Int) -> ClipboardContent {
        .image(Data(repeating: byte, count: bytes), typeName: "public.png")
    }

    private func history(_ items: [ClipboardItem]) -> ClipboardHistory {
        var history = ClipboardHistory()
        for item in items { history.add(item) }
        return history
    }

    @Test
    func keepsTheNewestTwenty() {
        let history = history((1...21).map { item(.text("\($0)")) })
        #expect(history.items.map(\.content) == (2...21).reversed().map { .text("\($0)") })
    }

    @Test
    func copyingTheSameThingMovesItToTheFront() {
        let picture = image(1, bytes: 3)
        let link = ClipboardContent.link("https://a.com", title: "Old")
        let renamedLink = ClipboardContent.link("https://a.com", title: "New")
        var history = history([item(.text("a")), item(link), item(picture)])

        let newText = item(.text("a"), after: 1)
        history.add(newText)
        #expect(history.items.map(\.content) == [.text("a"), picture, link])
        #expect(history.items.first == newText)

        history.add(item(renamedLink, after: 2))
        #expect(history.items.map(\.content) == [renamedLink, .text("a"), picture])

        history.add(item(picture, after: 3))
        #expect(history.items.map(\.content) == [picture, renamedLink, .text("a")])
    }

    @Test
    func imagesStayUnderFiftyMegabytesByDroppingTheOldestImages() {
        let images = (1...5).map { image($0, bytes: 10_000_000) }
        var history = history([item(.text("old"))] + images.map { item($0) } + [item(.text("new"))])
        #expect(history.items.count == 7)

        let small = image(6, bytes: 1)
        history.add(item(small))
        #expect(
            history.items.map(\.content)
                == [small, .text("new"), images[4], images[3], images[2], images[1], .text("old")])
    }

    @Test(arguments: [(ClipboardLifetime.hour, 3600.0), (.day, 86400)])
    func expiresOnTime(lifetime: ClipboardLifetime, seconds: TimeInterval) {
        var history = history([item(.text("old")), item(.text("new"), after: 10)])
        #expect(history.nextExpiry(lifetime: lifetime) == start.addingTimeInterval(seconds))

        history.removeExpired(at: start.addingTimeInterval(seconds - 1), lifetime: lifetime)
        #expect(history.items.count == 2)

        history.removeExpired(at: start.addingTimeInterval(seconds), lifetime: lifetime)
        #expect(history.items.map(\.content) == [.text("new")])
        #expect(history.nextExpiry(lifetime: lifetime) == start.addingTimeInterval(seconds + 10))
    }

    @Test
    func untilQuitNeverExpires() {
        var history = history([item(.text("a"))])
        history.removeExpired(at: .distantFuture, lifetime: .untilQuit)
        #expect(history.items.count == 1)
        #expect(history.nextExpiry(lifetime: .untilQuit) == nil)
    }

    @Test
    func anEmptyHistoryHasNoNextExpiry() {
        #expect(ClipboardHistory().nextExpiry(lifetime: .hour) == nil)
    }

    @Test
    func removesOneItemOrAll() {
        let first = item(.text("a"))
        var history = history([first, item(.text("b")), item(.text("c"))])
        history.remove(first.id)
        #expect(history.items.map(\.content) == [.text("c"), .text("b")])
        history.removeAll()
        #expect(history.items.isEmpty)
    }

    @Test(arguments: [ClipboardItem.self, ClipboardContent.self, ClipboardHistory.self, CleanedLink.self] as [Any.Type])
    func copiesCannotBeEncodedOrDescribeThemselves(type: Any.Type) {
        #expect(!(type is any Encodable.Type))
        #expect(!(type is any CustomStringConvertible.Type))
        #expect(!(type is any CustomDebugStringConvertible.Type))
    }
}
