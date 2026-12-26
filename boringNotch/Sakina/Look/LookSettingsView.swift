import Defaults
import SakinaKit
import SwiftUI

struct LookSettingsView: View {
    @Default(.islandStyle) private var style
    @Default(.lookColor) private var color
    @Default(.showsHorizon) private var showsHorizon

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Island style")
                    HStack(spacing: 12) {
                        ForEach(IslandStyle.allCases, id: \.self) { choice in
                            LookChoice(title: choice.title, isChosen: choice == style) {
                                style = choice
                            } preview: {
                                IslandPreview(palette: palette(choice))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 56)
                            }
                        }
                    }
                }
                Picker("Color", selection: $color) {
                    ForEach(LookColor.allCases, id: \.self) { color in
                        Text(color.title).tag(color)
                    }
                }
                Toggle(isOn: $showsHorizon) {
                    Text("Horizon line")
                    Text("Shows where the day stands between Fajr and Isha")
                }
            }
            ClockSettingsSection(palette: palette(style))
            CompanionSettingsSection()
        }
        .accentColor(.effectiveAccent)
        .navigationTitle("Look")
        .onAppear { LookState.shared.refresh() }
        .background {
            TimelineView(.everyMinute) { timeline in
                Color.clear
                    .onChange(of: timeline.date) { LookState.shared.refresh() }
            }
        }
    }

    private func palette(_ style: IslandStyle) -> LookPalette {
        LookPalette(style: style, color: color, sky: LookState.shared.sky)
    }
}

private struct IslandPreview: View {
    let palette: LookPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Capsule()
                .fill(.look(.ink))
                .frame(width: 44, height: 5)
            Capsule()
                .fill(.look(.secondary))
                .frame(width: 30, height: 4)
            Capsule()
                .fill(.look(.accent))
                .frame(height: 3)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            IslandFill(palette: palette, isSolid: true)
                .opacity(palette.backgroundOpacity)
        }
        .background {
            LinearGradient(
                colors: [Color(.sRGB, red: 0.95, green: 0.6, blue: 0.4), Color(.sRGB, red: 0.3, green: 0.5, blue: 0.9)],
                startPoint: .leading, endPoint: .trailing
            )
        }
        .look(palette)
    }
}

private extension IslandStyle {
    var title: String {
        switch self {
        case .night: String(localized: "islandStyle.night", defaultValue: "Night")
        case .morning: String(localized: "islandStyle.morning", defaultValue: "Morning")
        case .glass: String(localized: "islandStyle.glass", defaultValue: "Glass")
        case .sky: String(localized: "islandStyle.sky", defaultValue: "Sky")
        }
    }
}

extension LookColor {
    var title: String {
        switch self {
        case .sky: String(localized: "lookColor.sky", defaultValue: "Follows the sky")
        case .gold: String(localized: "lookColor.gold", defaultValue: "Gold")
        case .sea: String(localized: "lookColor.sea", defaultValue: "Sea")
        case .rose: String(localized: "lookColor.rose", defaultValue: "Rose")
        case .sand: String(localized: "lookColor.sand", defaultValue: "Sand")
        }
    }
}
