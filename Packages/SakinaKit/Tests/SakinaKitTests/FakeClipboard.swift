import Foundation
import SakinaKit

@MainActor
final class FakeClipboard: ClipboardAccess {
    private(set) var changeCount = 1
    private(set) var reads: [String] = []
    private(set) var writes: [ClipboardContent] = []
    private(set) var clearCount = 0
    private(set) var itemCountReads = 0
    var failingWrites = 0
    var typeNames: Set<String>
    var onRead: (() -> Void)?
    var onWrite: (() -> Void)?

    private var items: Int
    private var strings: [String: String]
    private var images: [String: Data]

    init(
        _ strings: [String: String] = [:], images: [String: Data] = [:], otherTypes: Set<String> = [],
        itemCount: Int = 1
    ) {
        self.strings = strings
        self.images = images
        items = itemCount
        typeNames = otherTypes.union(strings.keys).union(images.keys)
    }

    var itemCount: Int {
        itemCountReads += 1
        return items
    }

    func replace(
        _ strings: [String: String] = [:], images: [String: Data] = [:], otherTypes: Set<String> = [],
        itemCount: Int = 1
    ) {
        self.strings = strings
        self.images = images
        items = itemCount
        typeNames = otherTypes.union(strings.keys).union(images.keys)
        changeCount += 1
    }

    func string(forType name: String) -> String? {
        reads.append(name)
        let value = strings[name]
        onRead?()
        return value
    }

    func data(forType name: String) -> Data? {
        reads.append(name)
        let value = images[name]
        onRead?()
        return value
    }

    func write(_ content: ClipboardContent) -> ClipboardWrite {
        writes.append(content)
        guard failingWrites == 0 else {
            failingWrites -= 1
            replace(itemCount: 0)
            return ClipboardWrite(changeCount: finishedWrite(), isDone: false)
        }
        switch content {
        case .text(let text):
            replace(["public.utf8-plain-text": text])
        case .link(let link, let title):
            var strings = ["public.utf8-plain-text": link, "public.url": link]
            strings["public.url-name"] = title
            replace(strings)
        case .image(let data, let typeName):
            replace(images: [typeName: data])
        }
        return ClipboardWrite(changeCount: finishedWrite(), isDone: true)
    }

    func clear() -> Int {
        clearCount += 1
        replace(itemCount: 0)
        return finishedWrite()
    }

    private func finishedWrite() -> Int {
        let count = changeCount
        onWrite?()
        return count
    }
}
