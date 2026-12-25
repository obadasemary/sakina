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
                .foregroundStyle(isProminent ? .black : .white)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(isProminent ? Color.prayerGreen : Color.prayerControl, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}
