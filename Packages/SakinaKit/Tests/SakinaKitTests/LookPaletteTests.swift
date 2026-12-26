import Foundation
import SakinaKit
import Testing

struct LookPaletteTests {
    private static let fixedColors = [
        0x34C759, 0xFF9F5A, 0xFF453A, 0x64A8FF, 0xC08CFF, 0x46CDCD, 0xF5D750, 0xFA96CD, 0x7674F0,
    ].map { RGB(hex: $0) }
    private static let gradientSteps = stride(from: 0, through: 1, by: 0.1)

    private static func palettes(_ style: IslandStyle, _ color: LookColor, every minutes: Int = 1) throws -> [LookPalette] {
        guard style == .sky || color == .sky else { return [LookPalette(style: style, color: color, sky: nil)] }
        let day = try CairoSky.day()
        let all = try CairoSky.minutes(of: day)
        return stride(from: 0, to: all.count, by: minutes).map {
            LookPalette(style: style, color: color, sky: day.colors(at: all[$0]))
        }
    }

    private static func under(_ palette: LookPalette, _ surface: LookPalette.Surface) throws -> [RGB] {
        let first = try #require(palette.background.first)
        let last = try #require(palette.background.last)
        let gradient = first == last ? [first] : gradientSteps.map { first.mixed(with: last, $0) }
        let plain = palette.backgroundOpacity == 1 ? gradient : gradient.flatMap { color in
            [RGB(hex: 0xFFFFFF), RGB(hex: 0)].map { $0.mixed(with: color, palette.backgroundOpacity) }
        }
        guard let fill = palette.fill(of: surface) else { return plain }
        let card = try #require(palette.fill(of: .card))
        let bases = surface == .card ? plain : plain + plain.map { $0.mixed(with: card.color, card.opacity) }
        return bases.map { $0.mixed(with: fill.color, fill.opacity) }
    }

    private static func worst(_ color: RGB, over surfaces: [RGB]) -> Double {
        surfaces.map(color.contrast).min() ?? 0
    }

    @Test(arguments: IslandStyle.allCases, LookColor.allCases)
    func textIsReadableAllDay(style: IslandStyle, color: LookColor) throws {
        for palette in try Self.palettes(style, color) {
            for surface in LookPalette.Surface.allCases {
                let look = palette.on(surface)
                let under = try Self.under(palette, surface)
                let worst = [look.ink, look.secondary, look.accent].map { Self.worst($0, over: under) }.min() ?? 0
                guard worst < 4.5 else { continue }
                Issue.record("\(style) \(color) \(surface): \(worst)")
                return
            }
        }
    }

    @Test(arguments: IslandStyle.allCases, LookColor.allCases)
    func fixedColorsAreReadableAllDay(style: IslandStyle, color: LookColor) throws {
        for palette in try Self.palettes(style, color, every: 5) {
            for surface in LookPalette.Surface.allCases {
                let look = palette.on(surface)
                let under = try Self.under(palette, surface)
                for fixed in Self.fixedColors {
                    let fill = look.visible(fixed)
                    let passes = Self.worst(look.readable(fixed), over: under) >= 4.5
                        && Self.worst(fill, over: under) >= 3
                        && look.ink(on: fill).contrast(with: fill) >= 4.5
                    guard !passes else { continue }
                    Issue.record("\(style) \(color) \(surface) \(fixed)")
                    return
                }
            }
        }
    }

    @Test(arguments: IslandStyle.allCases, LookColor.allCases)
    func progressIsVisibleOnItsTrackAllDay(style: IslandStyle, color: LookColor) throws {
        for palette in try Self.palettes(style, color, every: 5) {
            let control = try #require(palette.fill(of: .control))
            for surface in LookPalette.Surface.allCases {
                let look = palette.on(surface)
                let under = try Self.under(palette, surface)
                for track in [look.track, control] {
                    let onTrack = look.on(track: track)
                    let base = under.map { $0.mixed(with: track.color, track.opacity) }
                    for tint in Self.fixedColors + [look.accent] {
                        let worst = Self.worst(onTrack.visible(tint), over: base + under)
                        guard worst < 3 else { continue }
                        Issue.record("\(style) \(color) \(surface) \(tint): \(worst)")
                        return
                    }
                }
            }
        }
    }

    private struct Expected {
        let style: IslandStyle
        let background: [UInt32]
        var opacity = 1.0
        let ink: UInt32
        let secondary: UInt32
        let line: (UInt32, Double)
        let card: (UInt32, Double)
        let control: (UInt32, Double)
        let selected: (UInt32, Double)?
        let current: (UInt32, Double)
    }

    private static let expected = [
        Expected(
            style: .night, background: [0x000000], ink: 0xF5F5F7, secondary: 0xA0A0A6, line: (0xFFFFFF, 0.16),
            card: (0x161618, 1), control: (0x2C2C2E, 1), selected: (0xE8C36A, 0.25), current: (0x16301E, 1)
        ),
        Expected(
            style: .morning, background: [0xF6F0E4], ink: 0x1D2433, secondary: 0x646A78, line: (0x1D2433, 0.17),
            card: (0xFFFCF5, 1), control: (0xE6DCC8, 1), selected: nil, current: (0x34C759, 0.18)
        ),
        Expected(
            style: .glass, background: [0x181F2C], opacity: 0.8, ink: 0xFFFFFF, secondary: 0xE2E6ED,
            line: (0xFFFFFF, 0.26), card: (0, 0.22), control: (0, 0.42), selected: (0, 0.42), current: (0x16301E, 0.6)
        ),
        Expected(
            style: .sky, background: [0x070B1C, 0x141B3D], ink: 0xFFFFFF, secondary: 0xDCDFEA,
            line: (0xFFFFFF, 0.26), card: (0, 0.3), control: (0, 0.42), selected: (0, 0.42), current: (0x16301E, 0.6)
        ),
    ]

    private func expect(_ layer: LookPalette.Layer?, _ expected: (UInt32, Double), _ name: Comment) {
        #expect(layer?.color == RGB(hex: expected.0), name)
        #expect(layer?.opacity == expected.1, name)
    }

    @Test(arguments: IslandStyle.allCases)
    func everyStyleHasItsApprovedColors(style: IslandStyle) throws {
        let row = try #require(Self.expected.first { $0.style == style })
        let palette = LookPalette(style: style, color: .gold, sky: nil)
        #expect(palette.background == row.background.map { RGB(hex: $0) })
        #expect(palette.backgroundOpacity == row.opacity)
        #expect(palette.ink == RGB(hex: row.ink))
        #expect(palette.secondary == RGB(hex: row.secondary))
        expect(palette.line, row.line, "line")
        expect(palette.fill(of: .card), row.card, "card")
        expect(palette.fill(of: .control), row.control, "control")
        expect(palette.fill(of: .current), row.current, "current")
        if let selected = row.selected {
            expect(palette.fill(of: .selected), selected, "selected")
        }
        #expect(palette.fill(of: .background) == nil)
    }

    @Test(arguments: [(LookColor.gold, 0xE8C36A), (.sea, 0x7FD0C4), (.rose, 0xF0A0A8), (.sand, 0xD9C4A0)] as [(LookColor, UInt32)])
    func fixedAccentsAreMixedWithPlumOnlyInMorning(color: LookColor, hex: UInt32) {
        #expect(LookPalette(style: .night, color: color, sky: nil).accent == RGB(hex: hex))
        let morning = LookPalette(style: .morning, color: color, sky: nil)
        let mixed = RGB(hex: hex).mixed(with: RGB(hex: 0x3A1F2E), 0.6)
        #expect(morning.accent == mixed)
        #expect(morning.fill(of: .selected)?.color == mixed)
        #expect(morning.fill(of: .selected)?.opacity == 0.25)
    }

    @Test func marksKeepAColorThatTextCannotUse() {
        let gray = RGB(hex: 0x666666)
        #expect(LookPalette.night.visible(gray) == gray)
        #expect(LookPalette.night.readable(gray) != gray)
    }

    @Test func readableKeepsAColorThatAlreadyPasses() {
        for color in Self.fixedColors {
            #expect(LookPalette.night.readable(color) == color)
        }
        #expect(LookPalette.night.accent == RGB(hex: 0xE8C36A))
        #expect(LookPalette.night.secondary == RGB(hex: 0xA0A0A6))
    }

    @Test(arguments: IslandStyle.allCases)
    func adaptedColorsNeverJumpBetweenTwoMinutes(style: IslandStyle) throws {
        let palettes = try Self.palettes(style, .sky)
        for surface in LookPalette.Surface.allCases {
            let looks = palettes.map { $0.on(surface) }
            for (before, after) in zip(looks, looks.dropFirst()) {
                #expect(before.accent.distance(to: after.accent) < 0.05)
                #expect(before.secondary.distance(to: after.secondary) < 0.05)
                for fixed in Self.fixedColors {
                    #expect(before.readable(fixed).distance(to: after.readable(fixed)) < 0.05)
                }
            }
        }
    }

    @Test func extremeColorsStayReadable() throws {
        for style in IslandStyle.allCases {
            for palette in try Self.palettes(style, .sky, every: 60) {
                let under = try Self.under(palette, .background)
                for color in [0x000000, 0xFFFFFF, 0x0000FF, 0x808080, 0x101020].map({ RGB(hex: $0) }) {
                    #expect(Self.worst(palette.readable(color), over: under) >= 4.5)
                }
            }
        }
    }

    @Test func morningIsTheOnlyLightStyle() {
        for style in IslandStyle.allCases {
            #expect(LookPalette(style: style, color: .gold, sky: nil).isLight == (style == .morning))
        }
    }

    @Test func withoutASkyTheAccentIsGoldAndTheSkyIsNight() {
        let palette = LookPalette(style: .sky, color: .sky, sky: nil)
        #expect(palette.background == [RGB(hex: 0x070B1C), RGB(hex: 0x141B3D)])
        #expect(palette.accent == RGB(hex: 0xE8C36A))
        #expect(LookPalette(style: .night, color: .sky, sky: nil) == .night)
    }
}
