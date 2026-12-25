import Foundation
import SakinaKit

@MainActor
final class FakeClipboard: ClipboardAccess {
    private(set) var changeCount = 1
    private(set) var reads: [String] = []
    private(set) var writes: [ClipboardContent] = []
    private(set) var clearCount = 0
    var itemCount: Int
    var typeNames: Set<String>
    var onRead: (() -> Void)?

    private var strings: [String: String]
    private var images: [String: Data]

    init(
        _ strings: [String: String] = [:], images: [String: Data] = [:], otherTypes: Set<String> = [],
        itemCount: Int = 1
    ) {
        self.strings = strings
        self.images = images
        self.itemCount = itemCount
        typeNames = otherTypes.union(strings.keys).union(images.keys)
    }

    func replace(
        _ strings: [String: String] = [:], images: [String: Data] = [:], otherTypes: Set<String> = [],
        itemCount: Int = 1
    ) {
        self.strings = strings
        self.images = images
        self.itemCount = itemCount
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

    func write(_ content: ClipboardContent) {
        writes.append(content)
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
    }

    func clear() {
        clearCount += 1
        replace(itemCount: 0)
    }
}
