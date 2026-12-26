import SakinaKit
import Testing

struct SquareKuficTests {
    @Test(arguments: ["0123456789", "٠١٢٣٤٥٦٧٨٩"])
    func everyDigitHasItsOwnShape(digits: String) throws {
        let shapes = try digits.map { try #require(SquareKufic.rows(for: $0)) }
        for shape in shapes {
            #expect(shape.count == 7)
            #expect(shape.allSatisfy { $0.count == 5 })
            #expect(shape.joined().contains(true))
        }
        #expect(Set(shapes).count == 10)
    }

    @Test(arguments: [
        ("2", "#####/....#/....#/#####/#..../#..../#####"), ("7", "#####/....#/....#/....#/....#/....#/....#"),
        ("٢", "#...#/#...#/#####/#..../#..../#..../#...."), ("٧", "#...#/#...#/#...#/#...#/##.##/.###./..#.."),
    ] as [(Character, String)])
    func digitsAreDrawnAsApproved(digit: Character, drawing: String) throws {
        let rows = try #require(SquareKufic.rows(for: digit))
        #expect(rows.map { String($0.map { $0 ? "#" : "." }) }.joined(separator: "/") == drawing)
    }

    @Test func theTwoSetsAreDrawnApart() {
        #expect(SquareKufic.rows(for: "4") != SquareKufic.rows(for: "٤"))
    }

    @Test(arguments: [":", "a", "۴", "½", "五", " "] as [Character])
    func otherCharactersHaveNoShape(character: Character) {
        #expect(SquareKufic.rows(for: character) == nil)
    }
}
