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
        let itemIDs: Set<UUID>
    }

    public private(set) var history = ClipboardHistory()
    public private(set) var lastCleaned: CleanedLink?

    private let clipboard: any ClipboardAccess
    @ObservationIgnored private var lastCount: Int
    @ObservationIgnored private var lastCleanedTitle: String?
    private var lastCleanedAt: Date?
    @ObservationIgnored private var knownCopy: KnownCopy?

    public init(clipboard: any ClipboardAccess) {
        self.clipboard = clipboard
        lastCount = clipboard.changeCount
    }

    public var hasNewCopy: Bool {
        clipboard.changeCount != lastCount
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
            options.recordsHistory || clipboard.typeNames.isSubset(of: ClipboardFilter.allowedLinkTypes),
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
                lastCleanedAt = now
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
        if let lastCleaned, let item = item(id),
            [lastCleaned.link, lastCleaned.original].contains(where: { item.holds(.link($0, title: nil)) })
        {
            forgetLastCleaning()
        }
        history.remove(id)
    }

    public func removeExpired(at now: Date, lifetime: ClipboardLifetime) {
        history.removeExpired(at: now, lifetime: lifetime)
        if let lastCleanedAt, lifetime.hasPassed(since: lastCleanedAt, at: now) {
            forgetLastCleaning()
        }
    }

    public func nextExpiry(lifetime: ClipboardLifetime) -> Date? {
        [history.nextExpiry(lifetime: lifetime), lastCleanedAt.flatMap(lifetime.expiry)].compactMap { $0 }.min()
    }

    public func eraseHistory() {
        history.removeAll()
    }

    public func forgetLastCleaning() {
        lastCleaned = nil
        lastCleanedTitle = nil
        lastCleanedAt = nil
    }

    public func clearAll() {
        if let knownCopy, knownCopy.changeCount == clipboard.changeCount,
            history.items.contains(where: { knownCopy.itemIDs.contains($0.id) })
        {
            lastCount = clipboard.clear()
        }
        knownCopy = nil
        history.removeAll()
        forgetLastCleaning()
    }

    private func item(_ id: UUID) -> ClipboardItem? {
        history.items.first { $0.id == id }
    }

    private func write(_ content: ClipboardContent) {
        lastCount = clipboard.write(content)
    }

    private func rememberCopy(of content: ClipboardContent) {
        let itemIDs = history.items.filter { $0.holds(content) }.map(\.id)
        knownCopy = KnownCopy(changeCount: lastCount, itemIDs: Set(itemIDs))
    }
}
