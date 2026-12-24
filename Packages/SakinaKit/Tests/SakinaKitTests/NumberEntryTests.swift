import Foundation
import SakinaKit
import Testing

struct NumberEntryTests {
    private func entry(_ value: Int, in range: ClosedRange<Int> = 1...604, language: String = "en") -> NumberEntry {
        let text = PrayerTimeText(language: language, region: Locale(identifier: "\(language)_EG"), timeZone: .gmt)
        return NumberEntry(value, in: range, format: text)
    }

    private func expectCommit(
        _ entry: inout NumberEntry, changes: Bool, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let changed = entry.commit()
        #expect(changed == changes, sourceLocation: sourceLocation)
    }

    @Test(arguments: [("en", "253"), ("ar", "٢٥٣")])
    func showsTheAppsDigits(language: String, expected: String) {
        #expect(entry(253, language: language).text == expected)
    }

    @Test(arguments: [
        ("300", 300), ("٣٠٠", 300), ("۳۰۰", 300), (" 300 ", 300), ("\u{200F}٣٠٠\u{200F}", 300), ("007", 7),
        ("604", 604), ("605", 604), ("٩٩٩٩", 604), (String(repeating: "9", count: 40), 604),
        ("1", 1), ("0", 1), ("-5", 1), ("-٥", 1),
    ])
    func understandsWhatIsTyped(typed: String, expected: Int) {
        var entry = entry(253)
        entry.text = typed
        expectCommit(&entry, changes: true)
        #expect(entry.value == expected)
        #expect(entry.text == "\(expected)")
    }

    @Test(arguments: ["", "   ", "abc", "صفحة", "12a", "-", "3.5", "½", "四", "5-"])
    func returnsToTheLastValue(typed: String) {
        var entry = entry(253, language: "ar")
        entry.text = typed
        expectCommit(&entry, changes: false)
        #expect(entry.value == 253)
        #expect(entry.text == "٢٥٣")
    }

    @Test func committingAnUntouchedNumberIsNotAChange() {
        var entry = entry(253)
        expectCommit(&entry, changes: false)
        entry.text = "٢٥٣"
        expectCommit(&entry, changes: false)
        #expect(entry.text == "253")
    }

    @Test func tooLargeANumberIsWrittenAsTheLargestEvenWhenItIsAlreadyChosen() {
        var entry = entry(604)
        entry.text = "9999"
        expectCommit(&entry, changes: false)
        #expect(entry.text == "604")
    }

    @Test func stepsStayInTheRange() {
        var entry = entry(603)
        entry.step(by: 1)
        #expect(entry.value == 604)
        entry.step(by: 1)
        #expect(entry.value == 604)
        entry.show(1)
        entry.step(by: -1)
        #expect(entry.value == 1)
        #expect(entry.text == "1")
    }

    @Test func aStepStartsFromWhatIsTyped() {
        var entry = entry(253)
        entry.text = "٣٠٠"
        entry.step(by: 1)
        #expect(entry.value == 301)
        entry.text = ""
        entry.step(by: -1)
        #expect(entry.value == 300)
    }

    @Test func aChangeFromElsewhereReplacesTheText() {
        var entry = entry(253)
        entry.text = "9"
        entry.show(254)
        #expect(entry.text == "254")
        expectCommit(&entry, changes: false)
        #expect(entry.value == 254)
    }

    @Test(arguments: [(0, 1), (-7, 1), (900, 604)])
    func aValueOutsideTheRangeIsBroughtIn(stored: Int, expected: Int) {
        #expect(entry(stored).value == expected)
        var shown = entry(5)
        shown.show(stored)
        #expect(shown.value == expected)
    }
}
