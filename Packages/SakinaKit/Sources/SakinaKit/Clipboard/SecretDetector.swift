import Foundation

public enum SecretDetector {
    private static let keyPrefixes = [
        "sk-", "sk_live_", "rk_live_", "ghp_", "gho_", "github_pat_", "glpat-", "xoxb-", "xoxp-", "AKIA", "AIza",
        "npm_",
    ]
    private static let shortestKey = 20
    private static let cardLengths = 13...19

    public static func looksSecret(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return isCardNumber(text) || isKey(text) || holdsPrivateKey(text)
    }

    private static func isCardNumber(_ text: String) -> Bool {
        var digits: [Int] = []
        for byte in text.utf8 {
            switch byte {
            case UInt8(ascii: "0")...UInt8(ascii: "9"): digits.append(Int(byte - UInt8(ascii: "0")))
            case UInt8(ascii: " "), UInt8(ascii: "-"): continue
            default: return false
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
        text.count >= shortestKey
            && !text.unicodeScalars.contains(where: \.properties.isWhitespace)
            && keyPrefixes.contains(where: text.hasPrefix)
    }

    private static func holdsPrivateKey(_ text: String) -> Bool {
        text.range(of: "-----BEGIN [^\\r\\n]*PRIVATE KEY-----", options: .regularExpression) != nil
    }
}
