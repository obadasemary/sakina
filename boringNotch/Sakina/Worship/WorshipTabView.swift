import Defaults
import SwiftUI

struct WorshipTabView: View {
    @Default(.worshipPage) private var page
    @Environment(WorshipNotchState.self) private var worshipState
    private let services: WorshipServices
    private let onScrollAreaHover: (Bool) -> Void

    init(services: WorshipServices? = nil, onScrollAreaHover: @escaping (Bool) -> Void) {
        self.services = services ?? .shared
        self.onScrollAreaHover = onScrollAreaHover
    }

    var body: some View {
        HStack(spacing: 12) {
            PageRail(selection: $page)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        case .times:
            PrayerTabView(services: services)
        case .day:
            MyDayView(services: services, onScrollAreaHover: onScrollAreaHover)
        case .adhkar:
            AdhkarView(services: services, worshipState: worshipState, onScrollAreaHover: onScrollAreaHover)
        case .tasbeeh:
            TasbeehView(services: services, openings: worshipState.openings)
        case .quran:
            QuranPageView(
                text: services.timeText, openings: worshipState.openings, onScrollAreaHover: onScrollAreaHover
            )
        }
    }
}
