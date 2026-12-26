import AppKit
import SakinaKit
import SwiftUI

struct IslandBackground: View {
    private static let closing: TimeInterval = 0.5

    let isOpen: Bool

    var body: some View {
        ZStack {
            if isOpen {
                IslandFill(palette: LookState.shared.palette, isSolid: LookState.shared.isSolid)
                    .transition(.asymmetric(
                        insertion: .identity,
                        removal: .opacity.animation(.linear(duration: 0.05).delay(Self.closing))
                    ))
            }
            Color.black
                .opacity(isOpen ? 0 : 1)
        }
    }
}

struct IslandTopEdge: View {
    let isOpen: Bool

    var body: some View {
        let palette = LookState.shared.palette
        let edge = palette.backgroundOpacity == 1 ? Color(palette.background[0]) : .clear
        Rectangle()
            .fill(isOpen ? edge : .black)
    }
}

struct IslandFill: View {
    let palette: LookPalette
    let isSolid: Bool

    var body: some View {
        let isGlass = palette.backgroundOpacity < 1 && !isSolid
        LinearGradient(
            colors: [palette.background[0], palette.background[palette.background.count - 1]].map { Color($0) },
            startPoint: .top, endPoint: .bottom
        )
        .opacity(isGlass ? palette.backgroundOpacity : 1)
        .background {
            if isGlass {
                GlassBackdrop()
            }
        }
    }
}

private struct GlassBackdrop: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

extension View {
    func openIslandLook() -> some View {
        modifier(OpenIslandLook())
    }

    func look(_ palette: LookPalette) -> some View {
        environment(\.look, palette)
            .environment(\.colorScheme, palette.isLight ? .light : .dark)
    }
}

private struct OpenIslandLook: ViewModifier {
    func body(content: Content) -> some View {
        content
            .look(LookState.shared.palette)
    }
}
