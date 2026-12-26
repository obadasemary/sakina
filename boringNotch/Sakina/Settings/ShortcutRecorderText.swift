import Foundation

@MainActor
enum ShortcutRecorderText {
    private static let bundle = Bundle.main.resourceURL
        .map { $0.appendingPathComponent("KeyboardShortcuts_KeyboardShortcuts.bundle") }
        .flatMap(Bundle.init(url:))

    static func repair() {
        let key = "record_shortcut"
        guard let bundle, bundle.localizedString(forKey: key, value: nil, table: nil) == key else { return }
        object_setClass(bundle, RepairedBundle.self)
    }
}

private final class RepairedBundle: Bundle, @unchecked Sendable {
    override func localizedString(forKey key: String, value: String?, table tableName: String?) -> String {
        let text = super.localizedString(forKey: key, value: value, table: tableName)
        guard text == key else { return text }
        return Bundle.main.localizedString(forKey: key, value: value, table: nil)
    }
}
