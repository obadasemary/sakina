import Defaults
import SakinaKit
import SwiftUI

struct ClockCard: View {
    private static let dateSeconds = 4.0

    let style: ClockStyle
    let font: ClockFont
    var services: WorshipServices = .shared

    @Default(.hijriDayOffset) private var hijriDayOffset
    @State private var showsDate = false
    @State private var dateTask: Task<Void, Never>?

    var body: some View {
        let state = LookState.shared
        ZStack {
            if style.needsPrayerTimes, state.skyDay == nil {
                PageMessage(
                    icon: "moon.stars.fill",
                    title: services.configuration == nil
                        ? "Choose your city" : "Prayer times aren't available for this location.",
                    button: "Open Prayer Settings",
                    action: SettingsNavigation.shared.showPrayerSettings
                )
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .padding(8)
            } else {
                face(ClockContext(services: services, day: state.skyDay, now: state.now))
            }
        }
        .frame(width: ClockPen.size.width, height: ClockPen.size.height)
        .lookSurface(.card, in: RoundedRectangle(cornerRadius: 14))
        .onDisappear {
            dateTask?.cancel()
            showsDate = false
        }
    }

    private func spoken(_ clock: ClockContext) -> String {
        let time = "\(clock.timeWithPeriod), \(clock.weekday), \(clock.hijri)"
        if style == .makkah {
            return "\(clock.makkahName) \(clock.makkahTimeWithPeriod), \(clock.placeName) \(time)"
        }
        guard style == .untilPrayer, let title = clock.untilTitle, let left = clock.minutesLeft else { return time }
        return "\(title), \(clock.prayerText.length(minutes: left)), \(time)"
    }

    @ViewBuilder
    private func face(_ clock: ClockContext) -> some View {
        let drawing = ClockFace(style: style, font: font, clock: clock, showsDate: showsDate)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: spoken(clock)))
        if style.hidesDate {
            Button(action: showDate) {
                drawing
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            drawing
                .accessibilityAddTraits(.isStaticText)
        }
    }

    private func showDate() {
        dateTask?.cancel()
        showsDate = true
        dateTask = Task {
            try? await Task.sleep(for: .seconds(Self.dateSeconds))
            guard !Task.isCancelled else { return }
            showsDate = false
        }
    }
}

private struct ClockFace: View {
    let style: ClockStyle
    let font: ClockFont
    let clock: ClockContext
    let showsDate: Bool

    @Environment(\.look) private var look

    var body: some View {
        Canvas { canvas, _ in
            let pen = ClockPen(canvas: canvas, look: look, font: font, clock: clock)
            switch style {
            case .horizon: pen.drawHorizon(showsDate: showsDate)
            case .digits: pen.drawDigits()
            case .crescent: pen.drawCrescent()
            case .astrolabe: pen.drawAstrolabe()
            case .star: pen.drawStar()
            case .beads: pen.drawBeads()
            case .mashrabiya: pen.drawMashrabiya()
            case .kufic: pen.drawKufic()
            case .water: pen.drawWater()
            case .makkah: pen.drawMakkah()
            case .untilPrayer: pen.drawUntilPrayer(showsDate: showsDate)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

private extension ClockStyle {
    var hidesDate: Bool {
        self == .horizon || self == .untilPrayer
    }
}
