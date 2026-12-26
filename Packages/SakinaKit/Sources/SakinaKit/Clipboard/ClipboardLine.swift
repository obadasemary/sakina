extension ClipboardContent {
    private static let longestLine = 400

    public var line: String? {
        switch self {
        case .text(let text): Self.line(of: text)
        case .link(let link, _): Self.line(of: link)
        case .image: nil
        }
    }

    private static func line(of text: String) -> String {
        var line = String.UnicodeScalarView()
        var count = 0
        var hasSpaceBefore = false
        for scalar in text.unicodeScalars {
            if scalar.properties.isWhitespace {
                hasSpaceBefore = count > 0
                continue
            }
            guard count + (hasSpaceBefore ? 1 : 0) < longestLine else { break }
            if hasSpaceBefore {
                line.append(" ")
                count += 1
                hasSpaceBefore = false
            }
            line.append(scalar)
            count += 1
        }
        return String(line)
    }
}
