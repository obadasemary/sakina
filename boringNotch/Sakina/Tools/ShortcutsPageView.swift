import SakinaKit
import SwiftUI

struct ShortcutsPageView: View {
    var body: some View {
        KeepAwakeRow(controller: .shared)
    }
}

private struct KeepAwakeRow: View {
    let controller: KeepAwake

    private var text: PrayerTimeText { PlannerServices.shared.timeText }
    private var isOn: Bool { controller.session != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Image(systemName: KeepAwake.icon)
                    .font(.system(size: 13))
                    .foregroundStyle(isOn ? Color.prayerGold : .prayerSecondary)
                    .accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(isOn ? "Mac stays awake" : "Keep awake")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                    if let session = controller.session {
                        KeepAwakeTimeLeft(session: session, controller: controller, text: text)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                HStack(spacing: 3) {
                    ForEach(KeepAwakeLength.allCases, id: \.self, content: button)
                }
                .disabled(!controller.canStart && !isOn)
            }
            if let caption {
                Text(caption)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Color.prayerSecondary)
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isOn ? Color.keepAwakeCard : .prayerCard, in: RoundedRectangle(cornerRadius: 12))
        .onAppear { controller.check() }
    }

    private var caption: String? {
        if isOn { return String(localized: "The screen stays on too, which uses more battery.") }
        guard !controller.canStart, controller.power != .unread else { return nil }
        return text.digits(in: String(localized: "Battery is under 20%"))
    }

    private func button(for length: KeepAwakeLength) -> some View {
        KeepAwakeLengthButton(
            title: text.digits(in: length.title), isChosen: controller.session?.length == length
        ) {
            controller.choose(length)
        }
    }
}

private struct KeepAwakeTimeLeft: View {
    private static let redrawDelay: TimeInterval = 0.02

    let session: KeepAwakeSession
    let controller: KeepAwake
    let text: PrayerTimeText

    var body: some View {
        if let end = session.endsAt {
            TimelineView(.periodic(from: nextMinute(before: end), by: 60)) { _ in
                if let left = session.timeLeft(at: controller.now) {
                    Text("\(text.minutesLeft(left)) left")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color.prayerSecondary)
                }
            }
        }
    }

    private func nextMinute(before end: Date) -> Date {
        let left = end.timeIntervalSince(controller.now)
        return .now.addingTimeInterval(left - (left / 60).rounded(.down) * 60 + Self.redrawDelay)
    }
}

private struct KeepAwakeLengthButton: View {
    let title: String
    let isChosen: Bool
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: isChosen ? .semibold : .regular))
                .foregroundStyle(isChosen ? .black : .white)
                .padding(.horizontal, 9)
                .frame(height: 20)
                .background(isChosen ? Color.prayerGold : .prayerControl, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private extension KeepAwakeLength {
    var title: String {
        switch self {
        case .halfHour: String(localized: "30 min")
        case .hour: String(localized: "1 h")
        case .twoHours: String(localized: "2 h")
        case .untilStopped: String(localized: "Until I stop it")
        }
    }
}

private extension PrayerTimeText {
    func minutesLeft(_ interval: TimeInterval) -> String {
        Duration.seconds(max(1, (interval / 60).rounded(.up)) * 60).formatted(
            .units(
                allowed: [.hours, .minutes],
                width: locale.language.languageCode == .arabic ? .wide : .abbreviated
            )
            .locale(locale)
        )
    }
}

private extension Color {
    static let keepAwakeCard = Color(red: 44 / 255, green: 38 / 255, blue: 20 / 255)
}
