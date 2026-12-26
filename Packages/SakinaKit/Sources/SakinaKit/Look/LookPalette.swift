public enum IslandStyle: String, CaseIterable, Codable, Sendable {
    case night, morning, glass, sky
}

public enum LookColor: String, CaseIterable, Codable, Sendable {
    case sky, gold, sea, rose, sand

    fileprivate func accent(_ sky: SkyColors?) -> RGB {
        switch self {
        case .sky: sky?.accent ?? Self.gold.accent(nil)
        case .gold: RGB(hex: 0xE8C36A)
        case .sea: RGB(hex: 0x7FD0C4)
        case .rose: RGB(hex: 0xF0A0A8)
        case .sand: RGB(hex: 0xD9C4A0)
        }
    }
}

public struct LookPalette: Equatable, Sendable {
    public enum Surface: CaseIterable, Sendable {
        case background, card, control, selected, current
    }

    public struct Layer: Equatable, Sendable {
        public let color: RGB
        public let opacity: Double

        public init(color: RGB, opacity: Double) {
            self.color = color
            self.opacity = opacity
        }

        func over(_ color: RGB) -> RGB {
            color.mixed(with: self.color, opacity)
        }
    }

    private struct Theme: Equatable {
        let background: [RGB]
        var backgroundOpacity = 1.0
        let ink: RGB
        let secondary: RGB
        let accent: RGB
        let line: Layer
        let card: Layer
        let control: Layer
        let selected: Layer
        let current: Layer
        var isLight = false

        func fill(of surface: Surface) -> Layer? {
            switch surface {
            case .background: nil
            case .card: card
            case .control: control
            case .selected: selected
            case .current: current
            }
        }

        func colors(under surface: Surface) -> [RGB] {
            let plain = background.flatMap { color in
                backgroundOpacity == 1 ? [color] : [RGB.white, .black].map { $0.mixed(with: color, backgroundOpacity) }
            }
            guard let fill = fill(of: surface) else { return plain }
            guard surface != .card else { return plain.map(fill.over) }
            return (plain + plain.map(card.over)).map(fill.over)
        }
    }

    public static let night = LookPalette(style: .night, color: .gold, sky: nil)

    private static let textContrast = 4.55
    private static let markContrast = 3.05
    private static let bisections = 12
    private static let plum = RGB(hex: 0x3A1F2E)
    private static let green = RGB(hex: 0x34C759)
    private static let deepGreen = RGB(hex: 0x16301E)

    public let surface: Surface?
    public let ink: RGB
    public let secondary: RGB
    public let accent: RGB
    private let theme: Theme
    private let under: [RGB]
    private let lightest: Double
    private let darkest: Double

    public init(style: IslandStyle, color: LookColor, sky: SkyColors?) {
        self.init(Self.theme(style, accent: color.accent(sky), sky: sky ?? .night), on: .background)
    }

    private init(_ theme: Theme, on surface: Surface) {
        self.init(theme, surface, under: theme.colors(under: surface))
    }

    private init(_ theme: Theme, _ surface: Surface?, under: [RGB]) {
        let luminances = under.map(\.luminance)
        let lightest = luminances.max() ?? 0
        let darkest = luminances.min() ?? 0
        func readable(_ color: RGB) -> RGB {
            Self.adapted(color, theme.isLight, lightest, darkest, to: Self.textContrast)
        }
        self.theme = theme
        self.surface = surface
        self.under = under
        self.lightest = lightest
        self.darkest = darkest
        ink = readable(theme.ink)
        secondary = readable(theme.secondary)
        accent = readable(theme.accent)
    }

    public var background: [RGB] { theme.background }
    public var backgroundOpacity: Double { theme.backgroundOpacity }
    public var line: Layer { theme.line }
    public var track: Layer { Layer(color: secondary, opacity: 0.26) }
    public var isLight: Bool { theme.isLight }

    public func fill(of surface: Surface) -> Layer? {
        theme.fill(of: surface)
    }

    public func on(_ surface: Surface) -> LookPalette {
        surface == self.surface ? self : LookPalette(theme, on: surface)
    }

    public func on(track: Layer?) -> LookPalette {
        guard let track else { return self }
        return LookPalette(theme, nil, under: under + under.map(track.over))
    }

    public func readable(_ color: RGB) -> RGB {
        Self.adapted(color, isLight, lightest, darkest, to: Self.textContrast)
    }

    public func visible(_ color: RGB) -> RGB {
        Self.adapted(color, isLight, lightest, darkest, to: Self.markContrast)
    }

    public func ink(on fill: RGB) -> RGB {
        fill.contrast(with: .black) >= fill.contrast(with: .white) ? .black : .white
    }

    private static func adapted(
        _ color: RGB, _ isLight: Bool, _ lightest: Double, _ darkest: Double, to contrast: Double
    ) -> RGB {
        func passes(_ color: RGB) -> Bool {
            let luminance = color.luminance
            return min(RGB.contrast(luminance, lightest), RGB.contrast(luminance, darkest)) >= contrast
        }
        guard !passes(color) else { return color }
        let end = isLight ? plum : .white
        var failing = 0.0
        var passing = 1.0
        for _ in 0..<bisections {
            let middle = (failing + passing) / 2
            if passes(color.mixed(with: end, middle)) {
                passing = middle
            } else {
                failing = middle
            }
        }
        return color.mixed(with: end, passing)
    }

    private static func theme(_ style: IslandStyle, accent: RGB, sky: SkyColors) -> Theme {
        switch style {
        case .night:
            Theme(
                background: [.black],
                ink: RGB(hex: 0xF5F5F7), secondary: RGB(hex: 0xA0A0A6), accent: accent,
                line: Layer(color: .white, opacity: 0.16),
                card: Layer(color: RGB(hex: 0x161618), opacity: 1),
                control: Layer(color: RGB(hex: 0x2C2C2E), opacity: 1),
                selected: Layer(color: accent, opacity: 0.25),
                current: Layer(color: deepGreen, opacity: 1)
            )
        case .morning:
            Theme(
                background: [RGB(hex: 0xF6F0E4)],
                ink: RGB(hex: 0x1D2433), secondary: RGB(hex: 0x646A78), accent: accent.mixed(with: plum, 0.6),
                line: Layer(color: RGB(hex: 0x1D2433), opacity: 0.17),
                card: Layer(color: RGB(hex: 0xFFFCF5), opacity: 1),
                control: Layer(color: RGB(hex: 0xE6DCC8), opacity: 1),
                selected: Layer(color: accent.mixed(with: plum, 0.6), opacity: 0.25),
                current: Layer(color: green, opacity: 0.18),
                isLight: true
            )
        case .glass:
            shaded(
                [RGB(hex: 0x181F2C)], opacity: 0.8, secondary: RGB(hex: 0xE2E6ED), accent: accent, card: 0.22
            )
        case .sky:
            shaded([sky.top, sky.bottom], opacity: 1, secondary: RGB(hex: 0xDCDFEA), accent: accent, card: 0.3)
        }
    }

    private static func shaded(
        _ background: [RGB], opacity: Double, secondary: RGB, accent: RGB, card: Double
    ) -> Theme {
        let control = Layer(color: .black, opacity: 0.42)
        return Theme(
            background: background, backgroundOpacity: opacity,
            ink: .white, secondary: secondary, accent: accent,
            line: Layer(color: .white, opacity: 0.26),
            card: Layer(color: .black, opacity: card),
            control: control,
            selected: control,
            current: Layer(color: deepGreen, opacity: 0.6)
        )
    }
}
