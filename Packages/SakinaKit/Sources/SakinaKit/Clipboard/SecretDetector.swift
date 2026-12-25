import Foundation

public enum SecretDetector {
    private static let keyPrefixes = [
        "sk-", "sk_live_", "rk_live_", "ghp_", "gho_", "github_pat_", "glpat-", "xoxb-", "xoxp-", "AKIA", "AIza",
        "npm_",
    ]
    private static let privateKeyStart = "-----BEGIN "
    private static let privateKeyEnds = ["PRIVATE KEY-----", "PRIVATE KEY BLOCK-----"]
    private static let shortestKey = 20
    private static let cardLengths = 13...19

    public static func looksSecret(_ text: String) -> Bool {
        let visible = text.unicodeScalars.filter { $0.properties.generalCategory != .format }
        let text = String(visible).trimmingCharacters(in: .whitespacesAndNewlines)
        return isCardNumber(text) || isKey(text) || holdsPrivateKey(text)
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

    private static func holdsPrivateKey(_ text: String) -> Bool {
        let lines = text.utf8.split { $0 == UInt8(ascii: "\r") || $0 == UInt8(ascii: "\n") }
        return lines.contains { line in
            guard let start = line.firstRange(of: privateKeyStart.utf8) else { return false }
            let rest = line.suffix(from: start.upperBound)
            return privateKeyEnds.contains { rest.firstRange(of: $0.utf8) != nil }
        }
    }
}
