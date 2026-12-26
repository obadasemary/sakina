import Foundation

enum HTMLText {
    private static let mediaTags: Set<String> = [
        "img", "image", "picture", "svg", "video", "audio", "iframe", "object", "embed", "canvas",
    ]
    private static let rawTags: Set<String> = ["script", "style"]
    private static let inlineTags: Set<String> = [
        "a", "abbr", "b", "bdi", "bdo", "cite", "code", "em", "font", "i", "kbd", "mark", "q", "s", "small", "span",
        "strong", "sub", "sup", "u", "wbr",
    ]
    private static let namedEntities: [String: Unicode.Scalar] = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "ndash": "–", "mdash": "—",
        "hellip": "…", "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "laquo": "«", "raquo": "»",
        "bull": "•", "middot": "·", "copy": "©", "reg": "®", "trade": "™",
    ]
    private static let longestEntity = 16

    static func visibleText(in html: String) -> String? {
        content(of: html)?.text
    }

    static func linkTargets(in html: String) -> [String]? {
        content(of: html)?.targets
    }

    private static func content(of html: String) -> (text: String, targets: [String])? {
        let html = Array(html.unicodeScalars)
        var text = String.UnicodeScalarView()
        var targets: [String] = []
        var isInHead = false
        var index = 0

        while index < html.count {
            if starts(html, at: index, with: "<!--") {
                guard let end = firstIndex(of: "-->", in: html, from: index + 2) else { return nil }
                index = end + 3
            } else if html[index] == "<", let tag = tag(in: html, at: index) {
                guard let end = tag.end, !mediaTags.contains(tag.name) else { return nil }
                if tag.name == "a", !tag.isClosing, let target = linkTarget(in: html[(index + 2)..<(end - 1)]) {
                    targets.append(target)
                }
                index = end
                if tag.name == "head" {
                    isInHead = !tag.isClosing
                } else if tag.name == "body" {
                    isInHead = false
                }
                if rawTags.contains(tag.name), !tag.isClosing {
                    guard let close = firstIndex(of: "</" + tag.name, in: html, from: index) else { return nil }
                    index = close
                } else if !rawTags.contains(tag.name), !inlineTags.contains(tag.name) {
                    text.append(" ")
                }
            } else {
                let (scalar, next) = scalar(in: html, at: index)
                if !isInHead { text.append(scalar) }
                index = next
            }
        }
        guard !isInHead else { return nil }

        let words = text.split(whereSeparator: \.properties.isWhitespace).map { String($0) }
        return (words.joined(separator: " "), targets)
    }

    private static func linkTarget(in attributes: ArraySlice<Unicode.Scalar>) -> String? {
        var rest = attributes
        func skipSpace() {
            rest = rest.drop(while: \.properties.isWhitespace)
        }
        while !rest.isEmpty {
            rest = rest.drop { $0.properties.isWhitespace || $0 == "/" }
            let name = rest.prefix { !$0.properties.isWhitespace && $0 != "=" && $0 != "/" }
            rest = rest.dropFirst(name.count)
            skipSpace()
            var value: ArraySlice<Unicode.Scalar> = []
            if rest.first == "=" {
                rest = rest.dropFirst()
                skipSpace()
                if let quote = rest.first, quote == "\"" || quote == "'" {
                    value = rest.dropFirst().prefix { $0 != quote }
                    rest = rest.dropFirst(value.count + 2)
                } else {
                    value = rest.prefix { !$0.properties.isWhitespace }
                    rest = rest.dropFirst(value.count)
                }
            }
            if name.count == 4, starts(Array(name), at: 0, with: "href") { return decoded(value) }
        }
        return nil
    }

    private static func decoded(_ text: ArraySlice<Unicode.Scalar>) -> String {
        let text = Array(text)
        var decoded = String.UnicodeScalarView()
        var index = 0
        while index < text.count {
            let (scalar, next) = scalar(in: text, at: index)
            decoded.append(scalar)
            index = next
        }
        return String(decoded)
    }

    private static func tag(
        in html: [Unicode.Scalar], at start: Int
    ) -> (name: String, isClosing: Bool, end: Int?)? {
        var index = start + 1
        guard index < html.count else { return nil }
        let isClosing = html[index] == "/"
        if isClosing { index += 1 }
        guard index < html.count, isLetter(html[index]) || (!isClosing && "!?".unicodeScalars.contains(html[index]))
        else { return nil }

        var name = ""
        while index < html.count, !html[index].properties.isWhitespace, html[index] != ">", html[index] != "/" {
            name.unicodeScalars.append(html[index])
            index += 1
        }

        var quote: Unicode.Scalar?
        while index < html.count {
            let scalar = html[index]
            index += 1
            if let open = quote {
                if scalar == open { quote = nil }
            } else if scalar == "\"" || scalar == "'" {
                quote = scalar
            } else if scalar == ">" {
                return (name.lowercased(), isClosing, index)
            }
        }
        return (name.lowercased(), isClosing, nil)
    }

    private static func scalar(in html: [Unicode.Scalar], at index: Int) -> (Unicode.Scalar, next: Int) {
        let limit = min(index + longestEntity, html.count)
        guard html[index] == "&", let end = html[index..<limit].firstIndex(of: ";"),
            let decoded = decode(html[(index + 1)..<end])
        else { return (html[index], index + 1) }
        return (decoded, end + 1)
    }

    private static func decode(_ entity: ArraySlice<Unicode.Scalar>) -> Unicode.Scalar? {
        var name = ""
        name.unicodeScalars.append(contentsOf: entity)
        guard name.hasPrefix("#") else { return namedEntities[name] }

        let isHex = name.lowercased().hasPrefix("#x")
        let digits = name.dropFirst(isHex ? 2 : 1)
        guard !digits.isEmpty, digits.allSatisfy({ isHex ? $0.isHexDigit : $0.isNumber }) else { return nil }
        guard let value = UInt32(digits, radix: isHex ? 16 : 10), value > 0 else { return "\u{FFFD}" }
        return Unicode.Scalar(value) ?? "\u{FFFD}"
    }

    private static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        ("a"..."z").contains(scalar) || ("A"..."Z").contains(scalar)
    }

    private static func lowercased(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        ("A"..."Z").contains(scalar) ? Unicode.Scalar(UInt8(scalar.value) + 32) : scalar
    }

    private static func firstIndex(of text: String, in html: [Unicode.Scalar], from start: Int) -> Int? {
        guard start < html.count else { return nil }
        return (start..<html.count).first { starts(html, at: $0, with: text) }
    }

    private static func starts(_ html: [Unicode.Scalar], at index: Int, with text: String) -> Bool {
        var index = index
        for scalar in text.unicodeScalars {
            guard index < html.count, lowercased(html[index]) == scalar else { return false }
            index += 1
        }
        return true
    }
}
