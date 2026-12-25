import SwiftUI

@MainActor
struct TimelyAlertWings<Buttons: View> {
    static var sideWidth: CGFloat { 130 }

    let icon: String
    let text: String
    @ViewBuilder let buttons: Buttons

    func sides(on vm: BoringViewModel) -> NotchWings {
        .sides(
            width: Self.sideWidth,
            gap: vm.alertGap,
            leading: AnyView(TimelyAlertLabel(icon: icon, text: text)),
            trailing: AnyView(buttons)
        )
    }
}

struct TimelyAlertRow<Buttons: View>: View {
    let title: String
    let detail: String
    let gap: CGFloat
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Color.prayerSecondary)
                .fixedSize()
            buttons
        }
        .frame(width: 2 * TimelyAlertWings<Buttons>.sideWidth + gap)
        .padding(.top, 4)
        .padding(.bottom, 10)
    }
}

struct TimelyAlertHeader<Buttons: View>: View {
    let icon: String
    let title: String
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: 8) {
            TimelyAlertIcon(name: icon)
            Text(title)
                .foregroundStyle(.white)
                .lineLimit(1)
                .help(title)
            buttons
        }
        .font(.system(size: 12))
    }
}

private struct TimelyAlertLabel: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 7) {
            TimelyAlertIcon(name: icon)
            Text(text)
                .fontWeight(.bold)
                .foregroundStyle(.white)
        }
        .font(.system(size: 12))
        .lineLimit(1)
    }
}

private struct TimelyAlertIcon: View {
    let name: String

    var body: some View {
        Image(systemName: name)
            .foregroundStyle(Color.prayerGreen)
            .accessibilityHidden(true)
    }
}
