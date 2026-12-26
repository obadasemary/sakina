import SwiftUI

extension BoringViewModel {
    var alertGap: CGFloat {
        let screen = screenUUID.flatMap { NSScreen.screen(withUUID: $0) } ?? .main
        return screen?.safeAreaInsets.top ?? 0 > 0 ? closedNotchSize.width : 40
    }
}

struct NotchAlertButton: View {
    let title: Text
    var isProminent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            title
                .font(.system(size: 11, weight: isProminent ? .semibold : .regular))
                .foregroundStyle(.look(isProminent ? .inkOver(.sakinaGreen) : .ink))
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background {
                    if isProminent {
                        Capsule()
                            .fill(.look(.visible(.sakinaGreen)))
                    }
                }
                .lookSurface(isProminent ? nil : .control, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

struct NotchAlertIconButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.look(.ink))
                .frame(width: 20, height: 20)
                .lookSurface(.control, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}
