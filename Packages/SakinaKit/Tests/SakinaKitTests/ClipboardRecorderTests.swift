import Foundation
import Testing

@testable import SakinaKit

@MainActor
struct ClipboardRecorderTests {
    private static let text = "public.utf8-plain-text"
    private static let title = "public.url-name"
    private static let tracked = "https://a.com/?id=1&utm_source=x"
    private static let clean = "https://a.com/?id=1"

    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let both = ClipboardOptions(recordsHistory: true, cleansLinks: true)
    private let historyOnly = ClipboardOptions(recordsHistory: true)
    private let cleaningOnly = ClipboardOptions(cleansLinks: true)
    private let clipboard: FakeClipboard
    private let recorder: ClipboardRecorder

    init() {
        clipboard = FakeClipboard([Self.text: "before"])
        recorder = ClipboardRecorder(clipboard: clipboard)
    }

    @discardableResult
    private func check(_ options: ClipboardOptions, appsInFront: Set<String> = ["com.apple.Safari"]) -> CleanedLink? {
        recorder.check(options, appsInFront: appsInFront, appName: "Safari", now: now)
    }

    @discardableResult
    private func copyAndCheck(_ strings: [String: String], _ options: ClipboardOptions) -> CleanedLink? {
        clipboard.replace(strings)
        return check(options)
    }

    private func replaceDuringRead(_ number: Int, with text: String) {
        let target = clipboard.reads.count + number
        clipboard.onRead = { [weak clipboard] in
            guard let clipboard, clipboard.reads.count == target else { return }
            clipboard.onRead = nil
            clipboard.replace([Self.text: text])
        }
    }

    private var recorded: [ClipboardContent] {
        recorder.history.items.map(\.content)
    }

    @Test
    func nothingIsReadWhenTheCountHasNotChanged() {
        copyAndCheck([Self.text: "a"], both)
        let reads = clipboard.reads
        #expect(!reads.isEmpty)
        check(both)
        #expect(clipboard.reads == reads)
        #expect(recorded == [.text("a")])
    }

    @Test
    func aCopyIsRecordedWithItsAppAndTime() {
        copyAndCheck([Self.text: "a"], historyOnly)
        let item = recorder.history.items.first
        #expect(item?.appName == "Safari")
        #expect(item?.copiedAt == now)
        #expect(item?.originalLink == nil)
    }

    @Test
    func whatWasOnTheClipboardBeforeTurningOnIsNotRecorded() {
        check(both)
        clipboard.replace([Self.text: "still before"])
        recorder.skipCurrentCopy()
        check(both)
        #expect(clipboard.reads.isEmpty)
        #expect(recorded.isEmpty)
    }

    @Test
    func bothAreOffByDefault() {
        #expect(!ClipboardOptions().recordsHistory)
        #expect(!ClipboardOptions().cleansLinks)
        #expect(copyAndCheck([Self.text: Self.tracked], ClipboardOptions()) == nil)
        #expect(clipboard.reads.isEmpty)
        #expect(clipboard.writes.isEmpty)
        #expect(recorded.isEmpty)
    }

    @Test
    func aSkippedCopyIsNeverPickedUpLater() {
        clipboard.replace([Self.text: "hello"])
        check(both, appsInFront: ["com.apple.Passwords"])
        check(both)
        #expect(clipboard.reads.isEmpty)
        #expect(recorded.isEmpty)
    }

    @Test
    func aCopyMadeWhileBothAreOffIsNeverPickedUpLater() {
        copyAndCheck([Self.text: "hello"], ClipboardOptions())
        check(both)
        #expect(clipboard.reads.isEmpty)
        #expect(recorded.isEmpty)
    }

    @Test
    func aCopyThatChangesWhileBeingReadIsDropped() {
        replaceDuringRead(1, with: "newer")
        copyAndCheck([Self.text: "older"], both)
        #expect(recorded.isEmpty)
        check(both)
        #expect(recorded == [.text("newer")])
    }

    @Test
    func aLinkThatCannotBeReplacedIsRecordedAsItIs() {
        let cleaned = copyAndCheck([Self.text: Self.tracked, "public.rtf": "styled"], both)
        #expect(cleaned == nil)
        #expect(clipboard.writes.isEmpty)
        #expect(recorder.lastCleaned == nil)
        #expect(recorded == [.link(Self.tracked, title: nil)])
        #expect(recorder.history.items.first?.originalLink == nil)
    }

    @Test
    func aTrackedLinkIsReplacedAndItsOriginalKept() {
        let cleaned = copyAndCheck([Self.text: Self.tracked, Self.title: "A page"], both)
        #expect(cleaned == CleanedLink(link: Self.clean, original: Self.tracked, removedCount: 1))
        #expect(recorder.lastCleaned == cleaned)
        #expect(clipboard.writes == [.link(Self.clean, title: "A page")])
        #expect(recorded == [.link(Self.clean, title: "A page")])
        #expect(recorder.history.items.first?.originalLink == Self.tracked)
    }

    @Test(arguments: [1, 2])
    func aNewCopyDuringCleaningIsNotOverwritten(read: Int) {
        replaceDuringRead(read, with: "newer")
        #expect(copyAndCheck([Self.text: Self.tracked], both) == nil)
        #expect(clipboard.onRead == nil)
        #expect(clipboard.writes.isEmpty)
        #expect(recorder.lastCleaned == nil)
        #expect(recorded.isEmpty)
        check(both)
        #expect(recorded == [.text("newer")])
    }

    @Test
    func sakinasOwnWritesAreNotRecordedAgain() throws {
        copyAndCheck([Self.text: Self.tracked, Self.title: "A page"], both)
        copyAndCheck([Self.text: "a"], both)
        let items = recorder.history.items
        let reads = clipboard.reads

        recorder.copy(try #require(items.last).id)
        check(both)
        #expect(clipboard.writes.last == .link(Self.clean, title: "A page"))

        recorder.undoLastCleaning()
        check(both)
        #expect(clipboard.writes.last == .link(Self.tracked, title: "A page"))
        #expect(recorder.lastCleaned == nil)

        #expect(clipboard.writes.count == 3)
        #expect(clipboard.reads == reads)
        #expect(recorder.history.items == items)

        recorder.undoLastCleaning()
        #expect(clipboard.writes.count == 3)
    }

    @Test
    func copyingTheOriginalLinkIsNotCleanedAgain() throws {
        copyAndCheck([Self.text: Self.tracked, Self.title: "A page"], both)
        let items = recorder.history.items
        recorder.copyOriginalLink(of: try #require(items.first).id)
        #expect(check(both) == nil)
        #expect(clipboard.writes.last == .link(Self.tracked, title: "A page"))
        #expect(clipboard.writes.count == 2)
        #expect(recorder.history.items == items)
    }

    @Test
    func copyingWhatIsNotThereWritesNothing() throws {
        copyAndCheck([Self.text: "a"], both)
        recorder.copy(UUID())
        recorder.copyOriginalLink(of: try #require(recorder.history.items.first).id)
        recorder.undoLastCleaning()
        #expect(clipboard.writes.isEmpty)
    }

    @Test
    func cleaningAloneKeepsNoHistoryButOneOriginal() {
        copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        let second = "https://b.com/?utm_source=x"
        let cleaned = copyAndCheck([Self.text: second], cleaningOnly)
        #expect(cleaned?.original == second)
        #expect(recorder.lastCleaned == cleaned)
        copyAndCheck([Self.text: "a"], cleaningOnly)
        #expect(recorded.isEmpty)
        #expect(clipboard.writes.count == 2)
    }

    @Test
    func historyAloneChangesNothingOnTheClipboard() {
        #expect(copyAndCheck([Self.text: Self.tracked], historyOnly) == nil)
        #expect(clipboard.writes.isEmpty)
        #expect(clipboard.clearCount == 0)
        #expect(recorded == [.link(Self.tracked, title: nil)])
    }

    @Test
    func aSecretIsNeitherRecordedNorCleaned() {
        let secret = "gh" + "p_aB3dE5fG7hJ9kL1mN3pQ5rS7tU9vW1xY3zA5"
        copyAndCheck([Self.text: secret], both)
        copyAndCheck([Self.text: Self.tracked, Self.title: secret], both)
        #expect(!clipboard.reads.isEmpty)
        #expect(clipboard.writes.isEmpty)
        #expect(recorder.lastCleaned == nil)
        #expect(recorded.isEmpty)
    }

    @Test
    func clearAllEmptiesTheClipboardOnlyIfItHoldsAHistoryItem() {
        func clears(_ options: ClipboardOptions, _ text: String, then change: () -> Void = {}) -> Bool {
            copyAndCheck([Self.text: text], options)
            change()
            let clearCount = clipboard.clearCount
            let reads = clipboard.reads
            recorder.clearAll()
            #expect(recorder.history.items.isEmpty)
            #expect(clipboard.reads == reads)
            return clipboard.clearCount > clearCount
        }
        var newest: UUID { recorder.history.items.first?.id ?? UUID() }

        #expect(clears(both, "a"))
        #expect(clears(both, Self.tracked))
        #expect(clears(both, Self.tracked) { recorder.undoLastCleaning() })
        #expect(clears(both, Self.tracked) { recorder.copyOriginalLink(of: newest) })
        #expect(
            clears(both, "a") {
                let id = newest
                copyAndCheck([Self.text: "b"], both)
                recorder.copy(id)
            })
        #expect(
            clears(both, "a") {
                copyAndCheck([Self.text: "b"], both)
                copyAndCheck([Self.text: "a"], cleaningOnly)
            })
        #expect(clears(both, "a") { recorder.skipCurrentCopy() })

        #expect(!clears(both, "a") { clipboard.replace([Self.text: "unseen"]) })
        #expect(
            !clears(both, "a") {
                clipboard.replace([Self.text: "skipped"])
                recorder.skipCurrentCopy()
            })
        #expect(!clears(both, "a") { copyAndCheck([Self.text: "b"], ClipboardOptions()) })
        #expect(!clears(both, "a") { recorder.remove(newest) })
        #expect(!clears(cleaningOnly, Self.tracked))
        #expect(!clears(cleaningOnly, Self.tracked) { recorder.undoLastCleaning() })
    }

    @Test
    func aCopyMadeJustBeforeClearAllIsStillLookedAt() {
        copyAndCheck([Self.text: "a"], both)
        clipboard.replace([Self.text: "newer"])
        recorder.clearAll()
        check(both)
        #expect(recorded == [.text("newer")])
    }

    @Test
    func clearAllForgetsTheLastOriginalLink() {
        copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        recorder.clearAll()
        #expect(recorder.lastCleaned == nil)
        recorder.undoLastCleaning()
        #expect(clipboard.writes.count == 1)
    }

    @Test
    func expiredItemsAreRemoved() {
        copyAndCheck([Self.text: "a"], historyOnly)
        recorder.removeExpired(at: now.addingTimeInterval(3599), lifetime: .hour)
        #expect(recorded.count == 1)
        recorder.removeExpired(at: now.addingTimeInterval(3600), lifetime: .hour)
        #expect(recorded.isEmpty)
    }
}
