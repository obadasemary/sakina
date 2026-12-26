import Defaults
import SakinaKit
import SwiftUI

struct ClockSettingsSection: View {
    private static let previewScale: CGFloat = 0.6

    let palette: LookPalette

    @Default(.showsClock) private var showsClock
    @Default(.clockStyle) private var chosenStyle
    @Default(.clockFont) private var font

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("Clock on Home")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 129), spacing: 12)], spacing: 12) {
                    LookChoice(title: String(localized: "clock.off", defaultValue: "Off"), isChosen: !showsClock) {
                        showsClock = false
                    } preview: {
                        Image(systemName: "nosign")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: ClockPen.size.height * Self.previewScale)
                    }
                    ForEach(ClockStyle.allCases, id: \.self) { style in
                        LookChoice(title: style.title, isChosen: showsClock && style == chosenStyle) {
                            chosenStyle = style
                            showsClock = true
                        } preview: {
                            preview(of: style)
                        }
                    }
                }
            }
            Picker("Clock font", selection: $font) {
                ForEach(ClockFont.allCases, id: \.self) { font in
                    Text(font.title).tag(font)
                }
            }
            .disabled(!showsClock)
        }
    }

    private func preview(of style: ClockStyle) -> some View {
        ClockCard(style: style, font: font)
            .scaleEffect(Self.previewScale)
            .frame(width: ClockPen.size.width * Self.previewScale, height: ClockPen.size.height * Self.previewScale)
            .frame(maxWidth: .infinity)
            .background { IslandFill(palette: palette, isSolid: true) }
            .look(palette)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private extension ClockStyle {
    var title: String {
        switch self {
        case .horizon: String(localized: "clockStyle.horizon", defaultValue: "Horizon")
        case .digits: String(localized: "clockStyle.digits", defaultValue: "Digits")
        case .crescent: String(localized: "clockStyle.crescent", defaultValue: "Crescent")
        case .astrolabe: String(localized: "clockStyle.astrolabe", defaultValue: "Astrolabe")
        case .star: String(localized: "clockStyle.star", defaultValue: "Star")
        case .beads: String(localized: "clockStyle.beads", defaultValue: "Beads")
        case .mashrabiya: String(localized: "clockStyle.mashrabiya", defaultValue: "Mashrabiya")
        case .kufic: String(localized: "clockStyle.kufic", defaultValue: "Square Kufic")
        case .water: String(localized: "clockStyle.water", defaultValue: "Water clock")
        case .makkah: String(localized: "clockStyle.makkah", defaultValue: "Makkah")
        case .untilPrayer: String(localized: "clockStyle.untilPrayer", defaultValue: "Until prayer")
        }
    }
}

private extension ClockFont {
    var title: String {
        switch self {
        case .plain: String(localized: "clockFont.plain", defaultValue: "Plain")
        case .rounded: String(localized: "clockFont.rounded", defaultValue: "Rounded")
        case .plex: "Plex"
        }
    }
}
