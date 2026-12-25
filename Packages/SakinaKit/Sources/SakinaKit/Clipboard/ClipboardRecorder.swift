import Foundation
import Observation

public struct ClipboardOptions: Equatable, Sendable {
    public var recordsHistory, cleansLinks: Bool
    public var filter: ClipboardFilter

    public init(recordsHistory: Bool = false, cleansLinks: Bool = false, filter: ClipboardFilter = ClipboardFilter()) {
        self.recordsHistory = recordsHistory
        self.cleansLinks = cleansLinks
        self.filter = filter
    }
}

@MainActor @Observable
public final class ClipboardRecorder {
    private struct KnownCopy {
        let changeCount: Int
        let itemID: UUID
    }

    public private(set) var history = ClipboardHistory()
    public private(set) var lastCleaned: CleanedLink?

    private let clipboard: any ClipboardAccess
    @ObservationIgnored private var lastCount: Int
    @ObservationIgnored private var lastCleanedTitle: String?
    @ObservationIgnored private var knownCopy: KnownCopy?

    public init(clipboard: any ClipboardAccess) {
        self.clipboard = clipboard
        lastCount = clipboard.changeCount
    }

    public func skipCurrentCopy() {
        lastCount = clipboard.changeCount
    }

    @discardableResult
    public func check(
        _ options: ClipboardOptions, appsInFront: Set<String>, appName: String?, now: Date
    ) -> CleanedLink? {
        let count = clipboard.changeCount
        guard count != lastCount else { return nil }
        lastCount = count
        guard options.recordsHistory || options.cleansLinks,
            var content = options.filter.content(of: clipboard, appsInFront: appsInFront),
            clipboard.changeCount == count
        else { return nil }

        var cleaned: CleanedLink?
        if options.cleansLinks, case .link(let link, let title) = content, let shorter = LinkCleaner.clean(link) {
            let canReplace = options.filter.canReplaceLink(on: clipboard)
            guard clipboard.changeCount == count else { return nil }
            if canReplace {
                content = .link(shorter.link, title: title)
                write(content)
                cleaned = shorter
                lastCleaned = shorter
                lastCleanedTitle = title
            }
        }

        if options.recordsHistory {
            history.add(
                ClipboardItem(content: content, originalLink: cleaned?.original, appName: appName, copiedAt: now))
        }
        rememberCopy(of: content)
        return cleaned
    }

    public func copy(_ id: UUID) {
        guard let item = item(id) else { return }
        write(item.content)
        rememberCopy(of: item.content)
    }

    public func copyOriginalLink(of id: UUID) {
        guard let original = item(id)?.originalContent else { return }
        write(original)
        rememberCopy(of: original)
    }

    public func undoLastCleaning() {
        guard let lastCleaned else { return }
        let original = ClipboardContent.link(lastCleaned.original, title: lastCleanedTitle)
        write(original)
        rememberCopy(of: original)
        forgetLastCleaning()
    }

    public func remove(_ id: UUID) {
        history.remove(id)
    }

    public func removeExpired(at now: Date, lifetime: ClipboardLifetime) {
        history.removeExpired(at: now, lifetime: lifetime)
    }

    public func clearAll() {
        if let knownCopy, knownCopy.changeCount == clipboard.changeCount, item(knownCopy.itemID) != nil {
            clipboard.clear()
            lastCount = clipboard.changeCount
        }
        knownCopy = nil
        history.removeAll()
        forgetLastCleaning()
    }

    private func item(_ id: UUID) -> ClipboardItem? {
        history.items.first { $0.id == id }
    }

    private func write(_ content: ClipboardContent) {
        clipboard.write(content)
        lastCount = clipboard.changeCount
    }

    private func rememberCopy(of content: ClipboardContent) {
        knownCopy = history.item(holding: content).map { KnownCopy(changeCount: lastCount, itemID: $0.id) }
    }

    private func forgetLastCleaning() {
        lastCleaned = nil
        lastCleanedTitle = nil
    }
}
