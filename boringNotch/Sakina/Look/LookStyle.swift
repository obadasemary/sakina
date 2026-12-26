import AppKit
import SakinaKit
import SwiftUI

extension EnvironmentValues {
    @Entry var look = LookPalette.night
}

struct LookStyle: ShapeStyle {
    enum Role: Equatable {
        case ink, secondary, accent, line, track, inkOverAccent
        case fill(LookPalette.Surface)
        case readable(RGB)
        case visible(RGB)
        case inkOver(RGB)
    }

    let role: Role
    private var strength = 1.0

    init(role: Role) {
        self.role = role
    }

    func opacity(_ opacity: Double) -> LookStyle {
        var style = self
        style.strength *= opacity
        return style
    }

    func resolve(in environment: EnvironmentValues) -> Color {
        environment.look.color(role).opacity(strength)
    }
}

extension ShapeStyle where Self == LookStyle {
    static func look(_ role: LookStyle.Role) -> LookStyle {
        LookStyle(role: role)
    }
}

extension LookPalette {
    func color(_ role: LookStyle.Role) -> Color {
        switch role {
        case .ink: Color(ink)
        case .secondary: Color(secondary)
        case .accent: Color(accent)
        case .line: Color(line)
        case .track: Color(track)
        case .inkOverAccent: Color(ink(on: accent))
        case .fill(let surface): fill(of: surface).map { Color($0) } ?? .clear
        case .readable(let color): Color(readable(color))
        case .visible(let color): Color(visible(color))
        case .inkOver(let color): Color(ink(on: visible(color)))
        }
    }
}

extension View {
    func lookSurface(_ surface: LookPalette.Surface?, in shape: some InsettableShape) -> some View {
        lookInk(on: surface)
            .background {
                if let surface {
                    shape.fill(.look(.fill(surface)))
                }
            }
    }

    func lookInk(on surface: LookPalette.Surface?) -> some View {
        transformEnvironment(\.look) { look in
            if let surface {
                look = look.on(surface)
            }
        }
    }
}

extension Color {
    init(_ rgb: RGB) {
        self.init(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    init(_ layer: LookPalette.Layer) {
        self = Color(layer.color).opacity(layer.opacity)
    }
}

extension RGB {
    static let sakinaGold = RGB(hex: 0xE8C36A)
    static let sakinaGreen = RGB(hex: 0x34C759)
    static let focusOrange = RGB(hex: 0xFF9F5A)
    static let alertRed = RGB(hex: 0xFF453A)
    static let batteryYellow = RGB(hex: 0xFFD60A)

    init(_ color: NSColor) {
        guard let color = color.usingColorSpace(.sRGB) else {
            self.init(hex: 0x8E8E93)
            return
        }
        func channel(_ value: CGFloat) -> Double { min(max(Double(value), 0), 1) }
        self.init(
            red: channel(color.redComponent), green: channel(color.greenComponent), blue: channel(color.blueComponent)
        )
    }
}
