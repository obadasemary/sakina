import Observation
import SakinaKit
import SwiftUI

@MainActor
@Observable
final class WorshipNotchState {
    struct Scope: ViewModifier {
        let notchState: NotchState
        let notch: ObjectIdentifier

        @State private var worshipState = WorshipNotchState()
        @State private var dayState = DayNotchState()
        @State private var toolsState = ToolsNotchState()

        func body(content: Content) -> some View {
            content
                .environment(worshipState)
                .environment(dayState)
                .environment(toolsState)
                .onAppear { toolsState.watchLock() }
                .onChange(of: notchState, initial: true) {
                    LookState.shared.setOpen(notchState == .open, notch: notch)
                }
                .onDisappear { LookState.shared.setOpen(false, notch: notch) }
                .onChange(of: notchState) {
                    toolsState.coverClipboard()
                    switch notchState {
                    case .closed:
                        worshipState.chosenAdhkarSet = nil
                        dayState.returnToToday()
                        dayState.chosenHabit = nil
                    case .open: worshipState.openings += 1
                    }
                }
        }
    }

    var chosenAdhkarSet: AdhkarSetID?
    private(set) var openings = 0
}
