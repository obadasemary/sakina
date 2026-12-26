import SwiftUI

@MainActor
struct TimelyAlertWings<Buttons: View> {
    static var sideWidth: CGFloat { 130 }

    let icon: String
    var tint = Color.prayerGreen
    let text: String
    var width = Self.sideWidth
    @ViewBuilder let buttons: Buttons

    func sides(on vm: BoringViewModel) -> NotchWings {
        .sides(
            width: width,
            gap: vm.alertGap,
            leading: AnyView(TimelyAlertLabel(icon: icon, tint: tint, text: text)),
            trailing: AnyView(buttons)
        )
    }
}

struct TimelyAlertRow<Buttons: View>: View {
    let title: String
    let detail: String?
    let gap: CGFloat
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .help(title)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.prayerSecondary)
                    .lineLimit(1)
                    .help(detail)
            }
            buttons
        }
        .frame(width: 2 * TimelyAlertWings<Buttons>.sideWidth + gap)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .background(InactiveAppTooltips())
    }
}

struct TimelyAlertHeader<Buttons: View>: View {
    let icon: String?
    var tint = Color.prayerGreen
    let title: String
    var detail: String?
    @ViewBuilder let buttons: Buttons

    var body: some View {
        HStack(spacing: icon == nil ? 6 : 8) {
            if let icon {
                TimelyAlertIcon(name: icon, tint: tint)
            }
            Text(title)
                .foregroundStyle(.white)
                .help(title)
            if let detail {
                Text(detail)
                    .foregroundStyle(Color.prayerSecondary)
                    .help(detail)
            }
            buttons
        }
        .font(.system(size: 12))
        .lineLimit(1)
        .minimumScaleFactor(icon == nil ? 0.85 : 1)
    }
}

struct TimelyAlertStartButton: View {
    let action: () -> Void

    var body: some View {
        NotchAlertButton(title: Text("Start focus"), isProminent: true, action: action)
    }
}

struct TimelyAlertOKButton: View {
    var isCompact = false
    let action: () -> Void

    var body: some View {
        let title = String(localized: "timelyAlert.ok", defaultValue: "OK")
        if isCompact {
            NotchAlertIconButton(icon: "checkmark", title: title, action: action)
        } else {
            NotchAlertButton(title: Text(title), action: action)
        }
    }
}

private struct TimelyAlertLabel: View {
    let icon: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(spacing: 7) {
            TimelyAlertIcon(name: icon, tint: tint)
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
    let tint: Color

    var body: some View {
        Image(systemName: name)
            .foregroundStyle(tint)
            .accessibilityHidden(true)
    }
}
