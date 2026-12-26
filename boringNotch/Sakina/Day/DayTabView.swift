import Defaults
import SwiftUI

struct DayTabView: View {
    @Default(.dayPage) private var page
    @Environment(DayNotchState.self) private var dayState
    private let services: PlannerServices
    private let onScrollAreaHover: (Bool) -> Void

    init(services: PlannerServices? = nil, onScrollAreaHover: @escaping (Bool) -> Void) {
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
        case .overview:
            OverviewView(services: services, dayState: dayState, onScrollAreaHover: onScrollAreaHover) { page = $0 }
        case .tasks:
            TasksView(services: services, dayState: dayState, onScrollAreaHover: onScrollAreaHover)
        case .focus:
            FocusView(services: services)
        case .habits:
            HabitsView(services: services, dayState: dayState, onScrollAreaHover: onScrollAreaHover)
        }
    }
}
