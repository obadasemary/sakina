import Defaults
import SakinaKit
import SwiftUI

struct ShortcutsPageView: View {
    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 4)

    @Default(.shortcutTiles) private var shortcuts
    @EnvironmentObject private var vm: BoringViewModel

    private var runner: ShortcutRunner { .shared }

    var body: some View {
        let tiles = shortcuts.tiles
        VStack(spacing: 6) {
            KeepAwakeRow(controller: .shared)
            if tiles.isEmpty {
                AddShortcutButton(title: "Add shortcut")
            } else {
                LazyVGrid(columns: Self.columns, spacing: 6) {
                    ForEach(tiles) { tile in
                        ShortcutTileButton(tile: tile, state: runner.state(of: tile)) {
                            runner.run(tile)
                            vm.close()
                        }
                    }
                    if tiles.count < ShortcutTiles.limit {
                        AddShortcutButton(title: "Add")
                    }
                }
            }
        }
        .onChange(of: vm.notchState, initial: true) {
            if vm.notchState == .open {
                runner.check()
            }
        }
    }
}

private struct ShortcutTileButton: View {
    static let height: CGFloat = 38
    static let shape = RoundedRectangle(cornerRadius: 10)

    let tile: ShortcutTile
    let state: ShortcutRunner.State
    let action: () -> Void

    @Environment(\.look) private var look
    @State private var isHovered = false

    private var canRun: Bool { state == .ready || state == .failed }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                ShortcutTileIcon(action: tile.action, isMissing: state == .missing, color: look.color(.ink))
                    .font(.system(size: 12))
                    .frame(width: 16, height: 16)
                    .opacity(state == .missing ? 0.45 : 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text(tile.name)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.look(.ink))
                        .opacity(state == .missing ? 0.45 : 1)
                    if let note = state.note {
                        Text(note)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.look(state == .failed ? .readable(.focusOrange) : .secondary))
                    }
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 10)
            .frame(height: Self.height)
            .lookSurface(isHovered && canRun ? .control : .card, in: Self.shape)
            .contentShape(Self.shape)
        }
        .buttonStyle(ShortcutTileStyle())
        .disabled(!canRun)
        .onHover { isHovered = $0 }
        .tooltip(tile.name)
        .accessibilityLabel(tile.name)
        .accessibilityValue(state.note ?? "")
    }
}

private struct ShortcutTileStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

private struct AddShortcutButton: View {
    let title: LocalizedStringKey

    var body: some View {
        Button {
            SettingsNavigation.shared.showToolsSettings(at: .shortcuts)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "plus")
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(1)
            }
            .font(.system(size: 11.5))
            .foregroundStyle(.look(.secondary))
            .frame(maxWidth: .infinity)
            .frame(height: ShortcutTileButton.height)
            .overlay {
                ShortcutTileButton.shape
                    .strokeBorder(.look(.secondary).opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            .contentShape(ShortcutTileButton.shape)
        }
        .buttonStyle(.plain)
    }
}

private extension ShortcutRunner.State {
    var note: String? {
        switch self {
        case .ready: nil
        case .running: String(localized: "shortcut.running", defaultValue: "Running")
        case .failed: String(localized: "Couldn't run")
        case .missing: String(localized: "No longer exists")
        }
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
                    .foregroundStyle(.look(isOn ? .accent : .secondary))
                    .accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(isOn ? "Mac stays awake" : "Keep awake")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.look(.ink))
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
                    .foregroundStyle(.look(.secondary))
            }
        }
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .lookSurface(isOn ? .selected : .card, in: RoundedRectangle(cornerRadius: 12))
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
            TimelineView(.periodic(from: lastMinute(before: end), by: 60)) { _ in
                if let left = session.timeLeft(at: controller.now) {
                    Text("\(text.minutesLeft(left)) left")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.look(.secondary))
                }
            }
        }
    }

    private func lastMinute(before end: Date) -> Date {
        let left = end.timeIntervalSince(controller.now)
        return .now.addingTimeInterval(left - (left / 60).rounded(.up) * 60 + Self.redrawDelay)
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
                .foregroundStyle(.look(isChosen ? .inkOverAccent : .ink))
                .padding(.horizontal, 9)
                .frame(height: 20)
                .background {
                    if isChosen {
                        Capsule()
                            .fill(.look(.accent))
                    }
                }
                .lookSurface(isChosen ? nil : .control, in: Capsule())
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
