import AppKit
import SakinaKit

@MainActor
final class SystemClipboard: ClipboardAccess {
    private let pasteboard: NSPasteboard

    init(_ pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    var changeCount: Int {
        pasteboard.changeCount
    }

    var itemCount: Int {
        pasteboard.pasteboardItems?.count ?? 0
    }

    var typeNames: Set<String> {
        let markers = ClipboardFilter.neverReadTypes.intersection((pasteboard.types ?? []).map(\.rawValue))
        guard markers.isEmpty else { return markers }
        return Set((pasteboard.pasteboardItems ?? []).flatMap(\.types).map(\.rawValue))
    }

    var access: ClipboardController.Access {
        guard #available(macOS 15.4, *) else { return .allowed }
        switch pasteboard.accessBehavior {
        case .alwaysAllow: return .allowed
        case .alwaysDeny: return .blocked
        case .ask, .default: return .willAsk
        @unknown default: return .willAsk
        }
    }

    func string(forType name: String) -> String? {
        pasteboard.string(forType: NSPasteboard.PasteboardType(name))
    }

    func data(forType name: String) -> Data? {
        pasteboard.data(forType: NSPasteboard.PasteboardType(name))
    }

    func write(_ content: ClipboardContent) -> ClipboardWrite {
        let item = NSPasteboardItem()
        switch content {
        case .text(let text):
            item.setString(text, forType: .string)
        case .link(let link, let title):
            item.setString(link, forType: .URL)
            item.setString(link, forType: .string)
            if let title {
                item.setString(title, forType: NSPasteboard.PasteboardType("public.url-name"))
            }
        case .image(let data, let typeName):
            item.setData(data, forType: NSPasteboard.PasteboardType(typeName))
        }
        let count = clear()
        return ClipboardWrite(changeCount: count, isDone: pasteboard.writeObjects([item]))
    }

    func clear() -> Int {
        pasteboard.clearContents()
    }
}
