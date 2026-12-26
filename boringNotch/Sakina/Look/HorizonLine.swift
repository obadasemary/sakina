import Defaults
import SakinaKit
import SwiftUI

struct OpenHorizon: View {
    @Default(.showsHorizon) private var showsHorizon

    var body: some View {
        if showsHorizon, let day = LookState.shared.skyDay {
            HorizonLine(day: day, now: LookState.shared.now)
                .padding(.horizontal, 26)
                .padding(.bottom, 4)
        }
    }
}

struct HorizonLine: View {
    private static let prayers = SakinaPrayer.allCases.filter { $0 != .sunrise }
    private static let height: CGFloat = 12
    private static let margin: CGFloat = 4
    private static let dot: CGFloat = 6
    private static let marker: CGFloat = 9

    let day: SkyDay
    let now: Date

    var body: some View {
        GeometryReader { proxy in
            let length = proxy.size.width - 2 * Self.margin
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.look(.line))
                    .frame(width: length, height: 2)
                    .padding(.leading, Self.margin)
                Capsule()
                    .fill(.look(.accent))
                    .frame(width: length * day.horizon(at: now), height: 2)
                    .padding(.leading, Self.margin)
                ForEach(Self.prayers, id: \.self) { prayer in
                    circle(Self.dot, hasPassed(prayer) ? .accent : .secondary, at: length * day.position(of: prayer))
                }
                circle(Self.marker, .ink, at: length * day.horizon(at: now))
            }
            .frame(width: proxy.size.width, height: Self.height, alignment: .leading)
        }
        .frame(height: Self.height)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(String(localized: "overview.nextPrayer", defaultValue: "Next prayer"))
        .accessibilityValue(nextPrayer)
        .accessibilityAddTraits(.isStaticText)
    }

    private func circle(_ size: CGFloat, _ role: LookStyle.Role, at place: CGFloat) -> some View {
        Circle()
            .fill(.look(role))
            .frame(width: size, height: size)
            .padding(.leading, Self.margin + place - size / 2)
    }

    private func hasPassed(_ prayer: SakinaPrayer) -> Bool {
        day.times[prayer].map { $0 <= now } ?? false
    }

    private var nextPrayer: String {
        let worship = WorshipServices.shared
        guard let next = worship.configuration?.scheduler.next(after: now) else { return "" }
        return "\(next.prayer.title) \(worship.timeText.shortTime(next.time))"
    }
}
