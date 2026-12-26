import Foundation

public enum SecretDetector {
    private static let keyPrefixes = [
        "sk-", "sk_live_", "rk_live_", "ghp_", "gho_", "github_pat_", "glpat-", "xoxb-", "xoxp-", "AKIA", "AIza",
        "npm_",
    ]
    private static let privateKeyStart = "-----BEGIN "
    private static let privateKeyEnds = ["PRIVATE KEY-----", "PRIVATE KEY BLOCK-----"]
    private static let bearer = "bearer".map(String.init)
    private static let shortestKey = 20
    private static let quotes: Set<Unicode.Scalar> = ["\"", "'", "`", "“", "”", "‘", "’"]
    private static let cardLengths = 13...19

    public static func looksSecret(_ text: String) -> Bool {
        let visible = text.unicodeScalars.filter { $0.properties.generalCategory != .format }
        let text = String(visible).trimmingCharacters(in: .whitespacesAndNewlines)
        return isCardNumber(text) || isKey(text) || holdsNamedKey(text) || holdsPrivateKey(text)
    }

    private static func isCardNumber(_ text: String) -> Bool {
        var digits: [Int] = []
        for scalar in text.unicodeScalars {
            let properties = scalar.properties
            if properties.numericType == .decimal, let value = properties.numericValue {
                digits.append(Int(value))
            } else if !properties.isWhitespace, properties.generalCategory != .dashPunctuation {
                return false
            }
        }
        guard cardLengths.contains(digits.count) else { return false }

        let sum = digits.reversed().enumerated().reduce(0) { sum, digit in
            let value = digit.offset.isMultiple(of: 2) ? digit.element : digit.element * 2
            return sum + (value > 9 ? value - 9 : value)
        }
        return sum.isMultiple(of: 10)
    }

    private static func isKey(_ text: String) -> Bool {
        guard let word = text.unicodeScalars.split(whereSeparator: \.properties.isWhitespace).first.map(String.init)
        else { return false }
        return word.count >= shortestKey && keyPrefixes.contains(where: word.hasPrefix)
    }

    private static func holdsNamedKey(_ text: String) -> Bool {
        let scalars = text.unicodeScalars
        var isInLink = false
        var isInWord = false
        for index in scalars.indices {
            let scalar = scalars[index]
            if !isInWord, startsWithBearerKey(scalars[index...]) { return true }
            isInWord = scalar.properties.isAlphabetic
            if scalar.properties.isWhitespace || scalar == ";" || quotes.contains(scalar) {
                isInLink = false
            } else if scalar == ":" || scalar == "=" {
                let rest = scalars[scalars.index(after: index)...]
                if scalar == ":", rest.starts(with: "//".unicodeScalars) {
                    isInLink = true
                } else if !isInLink, startsWithKey(rest) {
                    return true
                }
            }
        }
        return false
    }

    private static func startsWithBearerKey(_ text: Substring.UnicodeScalarView) -> Bool {
        let word = text.prefix(bearer.count)
        guard word.elementsEqual(bearer, by: { $0.properties.lowercaseMapping == $1 }) else { return false }
        let rest = text[word.endIndex...]
        return rest.first?.properties.isWhitespace == true && startsWithKey(rest)
    }

    private static func startsWithKey(_ rest: Substring.UnicodeScalarView) -> Bool {
        var value = rest.drop { $0.properties.isWhitespace && !CharacterSet.newlines.contains($0) }
        if let first = value.first, quotes.contains(first) {
            value.removeFirst()
        }
        let start = value.prefix(shortestKey)
        guard start.count == shortestKey, start.allSatisfy(isKeyScalar) else { return false }
        return keyPrefixes.contains { start.starts(with: $0.unicodeScalars) }
    }

    private static func isKeyScalar(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "a"..."z", "A"..."Z", "0"..."9", "-", "_": true
        default: false
        }
    }

    private static func holdsPrivateKey(_ text: String) -> Bool {
        let lines = text.utf8.split { $0 == UInt8(ascii: "\r") || $0 == UInt8(ascii: "\n") }
        return lines.contains { line in
            guard let start = line.firstRange(of: privateKeyStart.utf8) else { return false }
            let rest = line.suffix(from: start.upperBound)
            return privateKeyEnds.contains { rest.firstRange(of: $0.utf8) != nil }
        }
    }
}
