import Defaults
import SakinaKit
import SwiftUI

enum HomeColumn: String, Defaults.Serializable {
    case clock, calendar

    static func saveFirstChoice() {
        guard Defaults[.homeColumn] == nil else { return }
        Defaults[.homeColumn] = Defaults[.showCalendar] ? .calendar : .clock
    }

    var other: HomeColumn {
        self == .clock ? .calendar : .clock
    }
}

struct HomeColumnView: View {
    private static let width: CGFloat = 215
    private static let widthBesideCamera: CGFloat = 170

    let isBesideCamera: Bool

    @EnvironmentObject private var vm: BoringViewModel
    @Default(.showCalendar) private var showsCalendar
    @Default(.showsClock) private var showsClock
    @Default(.homeColumn) private var choice
    @Default(.clockStyle) private var clockStyle
    @Default(.clockFont) private var clockFont

    var body: some View {
        if let column {
            HStack(alignment: .top, spacing: 7) {
                if canSwitch {
                    RoundArrow(
                        symbol: column == .clock ? "calendar" : "clock",
                        label: column == .clock ? "Show the calendar" : "Show the clock"
                    ) {
                        choice = column.other
                    }
                    .padding(.top, 4)
                }
                switch column {
                case .clock:
                    ClockCard(style: clockStyle, font: clockFont)
                case .calendar:
                    CalendarView()
                        .frame(width: isBesideCamera ? Self.widthBesideCamera : Self.width)
                        .onHover { isHovering in
                            vm.isHoveringCalendar = isHovering
                        }
                        .onDisappear { vm.isHoveringCalendar = false }
                        .environmentObject(vm)
                }
            }
            .transition(.opacity)
        }
    }

    private var canSwitch: Bool {
        showsClock && showsCalendar && !isBesideCamera
    }

    private var column: HomeColumn? {
        if canSwitch {
            return choice ?? .clock
        }
        if showsCalendar {
            return .calendar
        }
        return showsClock && !isBesideCamera ? .clock : nil
    }
}
