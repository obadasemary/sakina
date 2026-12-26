import Foundation
import Observation
import Testing

@testable import SakinaKit

@MainActor
struct ClipboardRecorderTests {
    private static let text = "public.utf8-plain-text"
    private static let title = "public.url-name"
    private nonisolated static let tracked = "https://a.com/?id=1&utm_source=x"
    private nonisolated static let clean = "https://a.com/?id=1"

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

    private func replaceAfterWrite(with text: String) {
        clipboard.onWrite = { [weak clipboard] in
            clipboard?.onWrite = nil
            clipboard?.replace([Self.text: text])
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
    func aNewCopyIsKnownBeforeItIsRead() {
        #expect(!recorder.hasNewCopy)
        clipboard.replace([Self.text: "new"])
        #expect(recorder.hasNewCopy)
        #expect(clipboard.reads.isEmpty)
        check(both)
        #expect(!recorder.hasNewCopy)
        recorder.copy(recorder.history.items[0].id)
        #expect(!recorder.hasNewCopy)
        clipboard.replace([Self.text: "newer"])
        recorder.skipCurrentCopy()
        #expect(!recorder.hasNewCopy)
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
    func clearAllEmptiesTheClipboardWhileAnyMatchingItemIsLeft() throws {
        copyAndCheck([Self.text: Self.tracked, "public.rtf": "styled"], both)
        copyAndCheck([Self.text: Self.tracked], both)
        #expect(recorded == [.link(Self.clean, title: nil), .link(Self.tracked, title: nil)])
        let newer = try #require(recorder.history.items.first)
        let older = try #require(recorder.history.items.last)

        recorder.copy(older.id)
        recorder.remove(newer.id)
        recorder.clearAll()
        #expect(clipboard.clearCount == 1)
    }

    @Test
    func aCopyRightAfterAWriteIsLookedAtAndNotWiped() {
        let writes: [(ClipboardRecorderTests) -> Void] = [
            { $0.copyAndCheck([Self.text: Self.tracked], $0.both) },
            { $0.recorder.copy($0.recorder.history.items.first?.id ?? UUID()) },
            { $0.recorder.copyOriginalLink(of: $0.recorder.history.items.first?.id ?? UUID()) },
            { $0.recorder.undoLastCleaning() },
        ]
        for write in writes {
            for clears in [false, true] {
                copyAndCheck([Self.text: Self.tracked], both)
                let writeCount = clipboard.writes.count
                let clearCount = clipboard.clearCount
                replaceAfterWrite(with: "from another app")
                write(self)
                #expect(clipboard.writes.count == writeCount + 1)
                if clears { recorder.clearAll() }
                #expect(clipboard.clearCount == clearCount)
                check(both)
                #expect(recorded.first == .text("from another app"))
                recorder.clearAll()
            }
        }
    }

    @Test
    func aCopyRightAfterClearAllIsStillLookedAt() {
        copyAndCheck([Self.text: "a"], both)
        replaceAfterWrite(with: "from another app")
        recorder.clearAll()
        #expect(clipboard.clearCount == 1)
        check(both)
        #expect(recorded == [.text("from another app")])
    }

    @Test
    func aCopyMadeJustBeforeClearAllIsStillLookedAt() {
        copyAndCheck([Self.text: "a"], both)
        clipboard.replace([Self.text: "newer"])
        recorder.clearAll()
        check(both)
        #expect(recorded == [.text("newer")])
    }

    @Test(arguments: [true, false])
    func aFailedCleaningPutsTheOriginalBackOnce(isRestored: Bool) {
        clipboard.failingWrites = isRestored ? 1 : 2
        let cleaned = copyAndCheck([Self.text: Self.tracked, Self.title: "A page"], both)
        #expect(cleaned == nil)
        #expect(recorder.lastCleaned == nil)
        #expect(clipboard.writes == [.link(Self.clean, title: "A page"), .link(Self.tracked, title: "A page")])
        #expect(recorded == [.link(Self.tracked, title: "A page")])
        #expect(recorder.history.items.first?.originalLink == nil)

        let reads = clipboard.reads
        #expect(!recorder.hasNewCopy)
        check(both)
        #expect(clipboard.reads == reads)
        #expect(clipboard.writes.count == 2)
        recorder.clearAll()
        #expect(clipboard.clearCount == (isRestored ? 1 : 0))
    }

    @Test
    func aFailedCleaningNeverReplacesANewerCopy() {
        clipboard.failingWrites = 1
        replaceAfterWrite(with: "newer")
        #expect(copyAndCheck([Self.text: Self.tracked], both) == nil)
        #expect(clipboard.writes == [.link(Self.clean, title: nil)])
        check(both)
        #expect(recorded == [.text("newer"), .link(Self.tracked, title: nil)])
    }

    @Test
    func aFailedCleaningKeepsTheOneBefore() {
        let first = copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        clipboard.failingWrites = 1
        copyAndCheck([Self.text: "https://b.com/?utm_source=x"], cleaningOnly)
        #expect(first != nil)
        #expect(recorder.lastCleaned == first)
    }

    @Test
    func aFailedCopyIsToldAndNotTakenForANewOne() throws {
        copyAndCheck([Self.text: Self.tracked], both)
        let items = recorder.history.items
        let id = try #require(items.first).id
        let reads = clipboard.reads
        let actions = [recorder.copy, recorder.copyOriginalLink]
        for action in actions {
            clipboard.failingWrites = 1
            #expect(!action(id))
            #expect(!recorder.hasNewCopy)
            check(both)
            #expect(clipboard.reads == reads)
            #expect(recorder.history.items == items)
            #expect(action(id))
        }
        #expect(!recorder.copy(UUID()))
        #expect(!recorder.copyOriginalLink(of: UUID()))

        clipboard.failingWrites = 1
        recorder.copy(id)
        recorder.clearAll()
        #expect(clipboard.clearCount == 0)
    }

    @Test
    func aFailedUndoCanBeTriedAgain() {
        let cleaned = copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        clipboard.failingWrites = 1
        recorder.undoLastCleaning()
        #expect(recorder.lastCleaned == cleaned)
        #expect(!recorder.hasNewCopy)
        recorder.undoLastCleaning()
        #expect(recorder.lastCleaned == nil)
        #expect(clipboard.writes.last == .link(Self.tracked, title: nil))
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
    func removingTheCleanedLinkForgetsItsOriginal() throws {
        copyAndCheck([Self.text: Self.tracked], both)
        recorder.remove(try #require(recorder.history.items.first).id)
        #expect(recorder.lastCleaned == nil)
        recorder.undoLastCleaning()
        #expect(clipboard.writes.count == 1)
    }

    @Test(arguments: [Self.tracked, Self.clean])
    func removingAnItemThatHoldsEitherFormForgetsTheLastCleaning(link: String) throws {
        copyAndCheck([Self.text: link], historyOnly)
        let id = try #require(recorder.history.items.first).id
        copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        #expect(recorder.lastCleaned != nil)
        recorder.remove(id)
        #expect(recorder.lastCleaned == nil)
    }

    @Test
    func removingSomethingElseKeepsTheLastCleaning() throws {
        copyAndCheck([Self.text: Self.tracked], both)
        copyAndCheck([Self.text: "a"], both)
        recorder.remove(try #require(recorder.history.items.first).id)
        recorder.remove(UUID())
        #expect(recorder.lastCleaned?.original == Self.tracked)
    }

    @Test(arguments: [true, false], [(ClipboardLifetime.hour, 3600.0), (.day, 86400)])
    func theLastCleaningExpiresOnTime(recordsHistory: Bool, limit: (lifetime: ClipboardLifetime, seconds: Double)) {
        copyAndCheck([Self.text: Self.tracked], ClipboardOptions(recordsHistory: recordsHistory, cleansLinks: true))
        recorder.removeExpired(at: now.addingTimeInterval(limit.seconds - 1), lifetime: limit.lifetime)
        #expect(recorder.lastCleaned != nil)
        recorder.removeExpired(at: now.addingTimeInterval(limit.seconds), lifetime: limit.lifetime)
        #expect(recorder.lastCleaned == nil)
        recorder.undoLastCleaning()
        #expect(clipboard.writes.count == 1)
    }

    @Test(arguments: [true, false])
    func theLastCleaningIsKeptUntilQuit(recordsHistory: Bool) {
        copyAndCheck([Self.text: Self.tracked], ClipboardOptions(recordsHistory: recordsHistory, cleansLinks: true))
        recorder.removeExpired(at: .distantFuture, lifetime: .untilQuit)
        #expect(recorder.lastCleaned != nil)
    }

    @Test
    func anOlderItemExpiringKeepsTheLastCleaning() {
        copyAndCheck([Self.text: "a"], both)
        clipboard.replace([Self.text: Self.tracked])
        recorder.check(both, appsInFront: ["com.apple.Safari"], appName: "Safari", now: now.addingTimeInterval(10))
        recorder.removeExpired(at: now.addingTimeInterval(3600), lifetime: .hour)
        #expect(recorded == [.link(Self.clean, title: nil)])
        #expect(recorder.lastCleaned != nil)
    }

    @Test
    func expiredItemsAreRemoved() {
        copyAndCheck([Self.text: "a"], historyOnly)
        recorder.removeExpired(at: now.addingTimeInterval(3599), lifetime: .hour)
        #expect(recorded.count == 1)
        recorder.removeExpired(at: now.addingTimeInterval(3600), lifetime: .hour)
        #expect(recorded.isEmpty)
    }

    @Test(arguments: ["public.rtf", "public.png", "public.utf8-tab-separated-values-text"])
    func cleaningAloneReadsNoCopyItCouldNotReplace(type: String) {
        clipboard.replace([Self.text: Self.tracked, "org.nspasteboard.source": "com.apple.Notes"], otherTypes: [type])
        #expect(check(cleaningOnly) == nil)
        #expect(clipboard.reads.isEmpty)
        check(both)
        #expect(clipboard.reads.isEmpty)
        #expect(recorded.isEmpty)
    }

    @Test(arguments: [(ClipboardLifetime.hour, 3600.0), (.day, 86400)])
    func theNextExpiryCoversTheLastCleaning(lifetime: ClipboardLifetime, seconds: TimeInterval) {
        #expect(recorder.nextExpiry(lifetime: lifetime) == nil)
        copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        #expect(recorder.nextExpiry(lifetime: lifetime) == now.addingTimeInterval(seconds))
        #expect(recorder.nextExpiry(lifetime: .untilQuit) == nil)
        recorder.undoLastCleaning()
        #expect(recorder.nextExpiry(lifetime: lifetime) == nil)
    }

    @Test(arguments: [true, false])
    func theNextExpiryIsTheEarlierOfItemsAndTheLastCleaning(cleansFirst: Bool) {
        let copies = [([Self.text: Self.tracked], cleaningOnly), ([Self.text: "a"], both)]
        for (index, copy) in (cleansFirst ? copies : copies.reversed()).enumerated() {
            clipboard.replace(copy.0)
            recorder.check(
                copy.1, appsInFront: ["com.apple.Safari"], appName: nil, now: now.addingTimeInterval(Double(index) * 10))
        }
        #expect(recorder.lastCleaned != nil)
        #expect(recorded == [.text("a")])
        #expect(recorder.nextExpiry(lifetime: .hour) == now.addingTimeInterval(3600))
        recorder.removeExpired(at: now.addingTimeInterval(3600), lifetime: .hour)
        #expect((recorder.lastCleaned == nil) == cleansFirst)
        #expect(recorder.nextExpiry(lifetime: .hour) == now.addingTimeInterval(3610))
        #expect(recorder.nextExpiry(lifetime: .untilQuit) == nil)
    }

    @Test
    func aNewCleaningTellsWhoeverWatchesTheNextExpiry() async {
        await confirmation { changed in
            withObservationTracking {
                _ = recorder.nextExpiry(lifetime: .hour)
            } onChange: {
                changed()
            }
            copyAndCheck([Self.text: Self.tracked], cleaningOnly)
        }
    }

    @Test
    func erasingTheHistoryKeepsTheClipboardAndTheLastCleaning() {
        let cleaned = copyAndCheck([Self.text: Self.tracked, Self.title: "A page"], both)
        let reads = clipboard.reads
        recorder.eraseHistory()
        #expect(recorded.isEmpty)
        #expect(clipboard.clearCount == 0)
        #expect(clipboard.writes == [.link(Self.clean, title: "A page")])
        #expect(clipboard.reads == reads)
        #expect(cleaned != nil)
        #expect(recorder.lastCleaned == cleaned)
        recorder.undoLastCleaning()
        #expect(clipboard.writes.last == .link(Self.tracked, title: "A page"))
    }

    @Test
    func forgettingTheLastCleaningKeepsTheHistoryAndTheClipboard() {
        copyAndCheck([Self.text: Self.tracked], both)
        let items = recorder.history.items
        recorder.forgetLastCleaning()
        #expect(recorder.lastCleaned == nil)
        #expect(recorder.history.items == items)
        recorder.undoLastCleaning()
        #expect(clipboard.writes.count == 1)
        #expect(clipboard.clearCount == 0)
    }
}
