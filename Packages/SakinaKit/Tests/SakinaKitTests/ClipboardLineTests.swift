import Foundation
import SakinaKit
import Testing

struct ClipboardLineTests {
    @Test(arguments: [
        ("one", "one"),
        ("  one\n\ttwo\r\n\u{2028}three  ", "one two three"),
        ("سطر\nEnglish 42", "سطر English 42"),
        (" \n ", ""),
    ])
    func textBecomesOneLine(text: String, line: String) {
        #expect(ClipboardContent.text(text).line == line)
    }

    @Test
    func aLongTextIsCut() {
        #expect(ClipboardContent.text(String(repeating: "a", count: 200_000)).line == String(repeating: "a", count: 400))
        let marks = "a" + String(repeating: "\u{301}", count: 100_000)
        #expect(ClipboardContent.text(marks).line?.unicodeScalars.count == 400)
        #expect(ClipboardContent.text(String(repeating: " ", count: 199_999) + "b").line == "b")
        let almostFull = String(repeating: "a", count: 399)
        #expect(ClipboardContent.text(almostFull + " b").line == almostFull)
        #expect(ClipboardContent.text(almostFull + "a b").line == almostFull + "a")
    }

    @Test
    func aLinkShowsItsAddressAndAnImageNoText() {
        #expect(ClipboardContent.link("https://example.com/a", title: "Page").line == "https://example.com/a")
        #expect(ClipboardContent.image(Data([1]), typeName: "public.png").line == nil)
    }
}
