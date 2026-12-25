import Foundation
import SakinaKit
import Testing

struct ShortcutTilesTests {
    private func tile(_ name: String, _ action: ShortcutTile.Action = .app(bundleIdentifier: "com.a.b")) -> ShortcutTile {
        ShortcutTile(name: name, action: action)
    }

    private func filled(_ count: Int) -> ShortcutTiles {
        var list = ShortcutTiles()
        for number in 0..<count { _ = list.add(tile("\(number)")) }
        return list
    }

    @Test
    func theNinthTileIsRefused() {
        var list = ShortcutTiles()
        #expect(list.tiles.isEmpty)
        let added = (1...9).map { list.add(tile("\($0)")) }
        #expect(added == [true, true, true, true, true, true, true, true, false])
        #expect(list.tiles.map(\.name) == ["1", "2", "3", "4", "5", "6", "7", "8"])
    }

    @Test(arguments: [
        (1, -1, ["1", "0", "2"]), (1, 1, ["0", "2", "1"]), (0, 2, ["1", "2", "0"]),
        (0, -1, ["0", "1", "2"]), (2, 1, ["0", "1", "2"]), (2, -9, ["2", "0", "1"]),
        (0, Int.max, ["1", "2", "0"]), (2, Int.min, ["2", "0", "1"]), (1, 0, ["0", "1", "2"]),
    ])
    func movingStopsAtBothEnds(index: Int, places: Int, names: [String]) {
        var list = filled(3)
        list.move(list.tiles[index].id, by: places)
        #expect(list.tiles.map(\.name) == names)
    }

    @Test
    func renamingTrimsAndIgnoresBlank() {
        var list = filled(2)
        let id = list.tiles[0].id
        list.rename(id, to: "  Focus \n")
        #expect(list.tiles.map(\.name) == ["Focus", "1"])
        for blank in ["", "   \n", "\u{200F}"] { list.rename(id, to: blank) }
        #expect(list.tiles.map(\.name) == ["Focus", "1"])
    }

    @Test
    func removingTakesOnlyThatTile() {
        var list = filled(3)
        list.remove(list.tiles[1].id)
        #expect(list.tiles.map(\.name) == ["0", "2"])
    }

    @Test
    func anUnknownTileChangesNothing() {
        var list = filled(2)
        let before = list
        list.rename(UUID(), to: "x")
        list.move(UUID(), by: 1)
        list.remove(UUID())
        #expect(list == before)
    }

    @Test(arguments: [
        ("github.com", "https://github.com"),
        ("http://a.com/b", "http://a.com/b"),
        ("  github.com/a?b=1#c \n", "https://github.com/a?b=1#c"),
        ("HTTP://A.com", "HTTP://A.com"),
        ("http://localhost:3000", "http://localhost:3000"),
        ("a.com:8080/x", "https://a.com:8080/x"),
        ("\u{200F}github.com", "https://github.com"),
        (" \u{202B} github.com/a\u{202C}\n\u{200E}", "https://github.com/a"),
        ("\u{2068}http://a.com/b\u{2069}", "http://a.com/b"),
    ])
    func acceptsWebLinks(text: String, link: String) {
        #expect(ShortcutTiles.link(from: text)?.absoluteString == link)
    }

    @Test(arguments: [
        "", "\u{200F}", "\u{200F}hello", "\u{200F}javascript:1", "hello", "file:///etc", "javascript:1", "shortcuts://run-shortcut?name=a",
        "mailto:a@b.com", "me@a.com", "ftp://a.com", "http://", "https:///x", "http:a.com",
        "com.example.app://open", "a.com://x", "hello.", ".com", "hello world.com", "see github.com", "https://a.com/b c", "localhost:3000",
    ])
    func refusesOtherLinks(text: String) {
        #expect(ShortcutTiles.link(from: text) == nil)
    }

    @Test
    func readsNamesThatContainBrackets() {
        let output = "Resize (2x) (8C1F2A40-1B2C-4D5E-8F90-A1B2C3D4E5F6)\n"
        #expect(SystemShortcut.list(from: output) == [
            SystemShortcut(name: "Resize (2x)", identifier: "8C1F2A40-1B2C-4D5E-8F90-A1B2C3D4E5F6")
        ])
    }

    @Test
    func readsArabicNamesAndSkipsBrokenLines() {
        let output = [
            "وضع التركيز (11111111-2222-3333-4444-555555555555)",
            "",
            "No identifier",
            "Not a UUID (2x)",
            "Short (11111111-2222-3333-4444-55555555555)",
            "Long (11111111-2222-3333-4444-5555555555555)",
            "Junk (11111111-2222-3333-4444-555555555555 x)",
            "Trailing (11111111-2222-3333-4444-555555555555) x",
            "Unclosed (11111111-2222-3333-4444-555555555555",
            "(11111111-2222-3333-4444-555555555555)",
            "  Spaced   (aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee)  ",
        ].joined(separator: "\r\n")
        #expect(SystemShortcut.list(from: output) == [
            SystemShortcut(name: "وضع التركيز", identifier: "11111111-2222-3333-4444-555555555555"),
            SystemShortcut(name: "Spaced", identifier: "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"),
        ])
    }

    @Test
    func survivesSavingAndLoading() throws {
        var list = ShortcutTiles()
        _ = list.add(tile("s", .shortcut(identifier: "11111111-2222-3333-4444-555555555555")))
        _ = list.add(tile("a", .app(bundleIdentifier: "com.apple.Safari")))
        _ = list.add(tile("l", .link(try #require(URL(string: "https://github.com")))))
        let loaded = try JSONDecoder().decode(ShortcutTiles.self, from: JSONEncoder().encode(list))
        #expect(loaded == list)
    }

    @Test
    func loadingKeepsOnlyTheFirstEight() throws {
        let tiles = (1...9).map { tile("\($0)") }
        let data = try JSONEncoder().encode(["tiles": tiles])
        let loaded = try JSONDecoder().decode(ShortcutTiles.self, from: data)
        #expect(loaded.tiles == Array(tiles.prefix(8)))
    }

    @Test(arguments: ["file:///etc", "javascript:1", "shortcuts://run-shortcut?name=a", "http:a.com", "https:///x"])
    func aTileWithAnotherLinkIsRefused(text: String) throws {
        var list = ShortcutTiles()
        let added = list.add(tile("l", .link(try #require(URL(string: text)))))
        #expect(!added)
        #expect(list.tiles.isEmpty)
    }

    @Test(arguments: ["HTTP://a.com", "https://localhost"])
    func aTileWithAWebLinkIsAdded(text: String) throws {
        var list = ShortcutTiles()
        let added = list.add(tile("l", .link(try #require(URL(string: text)))))
        #expect(added)
    }

    @Test(arguments: ["file:///etc", "javascript:1"])
    func loadingDropsOtherLinksBeforeTheLimit(text: String) throws {
        let bad = tile("bad", .link(try #require(URL(string: text))))
        let good = (1...9).map { tile("\($0)") }
        let data = try JSONEncoder().encode(["tiles": [bad] + good])
        let loaded = try JSONDecoder().decode(ShortcutTiles.self, from: data)
        #expect(loaded.tiles == Array(good.prefix(8)))
    }

    @Test(arguments: [
        #"{"id":"11111111-2222-3333-4444-555555555555","name":"x","action":{"script":{}}}"#,
        #"{"name":5}"#, "null", "7",
    ])
    func loadingSkipsABrokenTile(broken: String) throws {
        let good = [tile("1"), tile("2")]
        let encoded = try good.map { String(decoding: try JSONEncoder().encode($0), as: UTF8.self) }
        let json = #"{"tiles":[\#(encoded[0]),\#(broken),\#(encoded[1])]}"#
        let loaded = try JSONDecoder().decode(ShortcutTiles.self, from: Data(json.utf8))
        #expect(loaded.tiles == good)
    }
}
