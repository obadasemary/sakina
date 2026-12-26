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
