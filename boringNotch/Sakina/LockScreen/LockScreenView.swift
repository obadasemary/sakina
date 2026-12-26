import Defaults
import SakinaKit
import SwiftUI

struct LockScreenView: View {
    private static let gapWithoutNotch: CGFloat = 40

    let item: LockScreenItem
    let display: LockScreenDisplay

    var body: some View {
        NotchSides(
            leadingWidth: nil, trailingWidth: nil,
            gap: display.hasNotch ? display.notchSize.width + 10 : Self.gapWithoutNotch
        ) {
            ZStack(alignment: .leading) {
                LockScreenLeading(item: item, side: max(0, display.notchSize.height - 12))
            }
            ZStack(alignment: .trailing) {
                LockScreenTrailing(item: item)
            }
        }
        .frame(height: display.notchSize.height)
        .padding(.horizontal, cornerRadiusInsets.closed.bottom)
        .background(.black)
        .clipShape(NotchShape(
            topCornerRadius: cornerRadiusInsets.closed.top, bottomCornerRadius: cornerRadiusInsets.closed.bottom
        ))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .look(.night)
    }
}

private struct LockScreenLeading: View {
    let item: LockScreenItem
    let side: CGFloat

    var body: some View {
        switch item {
        case .song(let showsCover, _):
            SongMark(showsCover: showsCover, side: side)
        case .radio:
            LockScreenIcon(name: "radio", tint: .visible(.sakinaGold))
        case .timer, .timerFinished:
            LockScreenIcon(name: "timer", tint: .visible(.focusOrange))
        case .headphones:
            LockScreenIcon(name: "headphones", tint: .visible(.sakinaGreen))
        case .charging:
            HStack(spacing: 6) {
                LockScreenIcon(name: "bolt.fill", tint: .visible(.sakinaGreen))
                LockScreenText(text: String(localized: "lockScreen.charging", defaultValue: "Charging"))
            }
        case .adhan(let prayer, let time, let isSounding):
            let event = PrayerEvent(prayer: prayer, time: time)
            AdhanAlertLabel(alert: isSounding ? .adhan(event) : .silent(event))
        }
    }
}

private struct LockScreenTrailing: View {
    let item: LockScreenItem

    var body: some View {
        switch item {
        case .song(let showsCover, let timer):
            if let timer {
                TimerTime(timer: timer)
            } else {
                SongBars(showsCover: showsCover)
            }
        case .radio(let timer):
            if let timer {
                TimerTime(timer: timer)
            } else {
                PlayingBars(color: Color(.sakinaGold))
            }
        case .timer(let timer):
            TimerTime(timer: timer)
        case .timerFinished:
            LockScreenText(
                text: String(localized: "lockScreen.timerDone", defaultValue: "Done"), tint: .visible(.focusOrange)
            )
        case .headphones:
            LockScreenText(
                text: String(localized: "headphones.connected", defaultValue: "Connected"), tint: .visible(.sakinaGreen)
            )
        case .charging(let percent):
            LockScreenText(
                text: (Double(percent) / 100).formatted(.percent.locale(PlannerServices.shared.timeText.locale)),
                tint: .visible(.sakinaGreen)
            )
        case .adhan(_, _, let isSounding):
            if isSounding {
                AdhanLevelMeter()
            }
        }
    }
}

private struct LockScreenIcon: View {
    let name: String
    let tint: LookStyle.Role

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.look(tint))
            .accessibilityHidden(true)
    }
}

private struct LockScreenText: View {
    let text: String
    var tint = LookStyle.Role.ink

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.look(tint))
            .lineLimit(1)
            .fixedSize()
    }
}

private struct SongMark: View {
    @ObservedObject private var music = MusicManager.shared
    let showsCover: Bool
    let side: CGFloat

    var body: some View {
        if showsCover, let cover = music.musicAppCover {
            Image(nsImage: cover)
                .resizable()
                .frame(width: side, height: side)
                .clipShape(RoundedRectangle(cornerRadius: MusicPlayerImageSizes.cornerRadiusInset.closed))
                .accessibilityHidden(true)
        } else {
            LockScreenIcon(name: "music.note", tint: .secondary)
        }
    }
}

private struct SongBars: View {
    @ObservedObject private var music = MusicManager.shared
    let showsCover: Bool

    var body: some View {
        if showsCover, music.musicAppCover != nil, Defaults[.coloredSpectrogram] {
            PlayingBars(color: Color(nsColor: music.avgColor).ensureMinimumBrightness(factor: 0.6))
        } else {
            PlayingBars(color: .gray)
        }
    }
}

private struct PlayingBars: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let color: Color

    var body: some View {
        color
            .frame(width: 16, height: 14)
            .mask {
                AudioSpectrumView(isPlaying: .constant(!reduceMotion))
                    .frame(width: 16, height: 14)
            }
            .accessibilityHidden(true)
    }
}

private struct TimerTime: View {
    let timer: LockScreenTimer

    var body: some View {
        switch timer {
        case .paused(let seconds):
            time(seconds)
                .opacity(0.5)
        case .left, .spent:
            TimelineView(.periodic(from: timer.firstTick(at: .now), by: 1)) { context in
                time(timer.seconds(at: context.date))
            }
        }
    }

    private func time(_ seconds: TimeInterval) -> some View {
        Text(PlannerServices.shared.timeText.playbackTime(seconds))
            .font(.system(size: 12, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(.look(.visible(.focusOrange)))
            .fixedSize()
            .environment(\.layoutDirection, .leftToRight)
    }
}
