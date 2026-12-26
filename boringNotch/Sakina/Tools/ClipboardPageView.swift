import AppKit
import Defaults
import SakinaKit
import SwiftUI

struct ClipboardPageView: View {
    let onScrollAreaHover: (Bool) -> Void

    @Default(.recordsClipboard) private var recordsClipboard
    @Default(.cleansLinks) private var cleansLinks
    @Environment(ToolsNotchState.self) private var toolsState

    private var controller: ClipboardController { .shared }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear { controller.refreshAccess() }
            .onReceive(appActivations) { _ in controller.refreshAccess() }
    }

    private var appActivations: NotificationCenter.Publisher {
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)
    }

    @ViewBuilder
    private var content: some View {
        if !recordsClipboard, !cleansLinks {
            ClipboardIntro(willAsk: controller.access == .willAsk, turnOn: turnOn)
        } else if controller.access == .blocked {
            PageMessage(
                icon: "hand.raised.fill", title: "macOS is blocking Sakina from reading what you copy.",
                button: "Open System Settings", action: PrivacySettings.openClipboard
            )
        } else if !toolsState.showsClipboard {
            ClipboardCover(show: toolsState.showClipboard)
        } else if recordsClipboard {
            ClipboardHistoryPage(controller: controller, onScrollAreaHover: onScrollAreaHover)
        } else {
            CleanedLinkPage(controller: controller, turnOnHistory: turnOn)
        }
    }

    private func turnOn() {
        controller.turnOn()
        toolsState.showClipboard()
    }
}

@MainActor
enum PrivacySettings {
    static func openClipboard() {
        open("Privacy_Pasteboard")
    }

    static func openFocus() {
        open("Privacy_Focus")
    }

    private static func open(_ page: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(page)") {
            NSWorkspace.shared.open(url)
        }
    }
}

private struct ClipboardIntro: View {
    private static let lines: [LocalizedStringKey] = [
        "Kept in this Mac's memory only, gone when Sakina quits",
        "Skips passwords that their apps mark as private",
        "Removes tracking from links, with no internet use",
    ]

    let willAsk: Bool
    let turnOn: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PageTitle(text: "Clipboard history")
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Self.lines.indices, id: \.self) { index in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.look(.readable(.sakinaGreen)))
                                .accessibilityHidden(true)
                            Text(Self.lines[index])
                                .font(.system(size: 12))
                                .foregroundStyle(.look(.ink))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                Button(action: turnOn) {
                    Text("Turn on")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.look(.inkOverAccent))
                        .padding(.horizontal, 18)
                        .frame(height: 26)
                        .background(.look(.accent), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            if willAsk {
                Text("macOS will ask before Sakina reads what you copy. Choose Always Allow.")
                    .font(.system(size: 11))
                    .foregroundStyle(.look(.secondary))
            }
        }
    }
}

private struct ClipboardCover: View {
    let show: () -> Void

    var body: some View {
        Button(action: show) {
            VStack(spacing: 8) {
                Image(systemName: "eye.slash.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(.look(.accent))
                    .accessibilityHidden(true)
                Text("Click to show what you copied")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.look(.ink))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct ClipboardHistoryPage: View {
    let controller: ClipboardController
    let onScrollAreaHover: (Bool) -> Void

    var body: some View {
        let items = controller.recorder.history.items
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                PageTitle(text: "Clipboard history")
                caption(items.count)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.look(.secondary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                if controller.isPaused {
                    ResumeButton(controller: controller)
                } else {
                    PageButton(icon: "pause.fill", title: "Pause") { controller.setPaused(true) }
                }
                if !items.isEmpty {
                    PageButton(icon: "trash", title: "Clear all") { controller.recorder.clearAll() }
                }
            }
            .lineLimit(1)
            .frame(height: 22)
            if items.isEmpty {
                QuietText(text: "Nothing copied yet")
                    .frame(maxHeight: .infinity)
            } else {
                ClipboardList(items: items, recorder: controller.recorder, onScrollAreaHover: onScrollAreaHover)
            }
        }
    }

    @ViewBuilder
    private func caption(_ count: Int) -> some View {
        if controller.isPaused {
            Text("Paused. New copies aren't recorded.")
        } else if count > 0 {
            let text = PlannerServices.shared.timeText
            Text(String(localized: "\(text.number(count)) items, in memory only (\(count))", locale: text.locale))
        } else {
            Spacer(minLength: 0)
        }
    }
}

private struct ClipboardList: View {
    private struct Copy: Equatable {
        let id = UUID()
        let item: ClipboardItem.ID
    }

    private static let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 2)

    let items: [ClipboardItem]
    let recorder: ClipboardRecorder
    let onScrollAreaHover: (Bool) -> Void

    @State private var lastCopy: Copy?
    @State private var isScrollable = false

    var body: some View {
        ScrollArea(fadesTop: true, onOverflowChange: { isScrollable = $0 }) {
            TimelineView(.periodic(from: .now, by: 60)) { timeline in
                LazyVGrid(columns: Self.columns, spacing: 5) {
                    ForEach(items) { item in
                        ClipboardRow(
                            item: item, now: timeline.date, isCopied: lastCopy?.item == item.id,
                            copy: { copy(item, with: recorder.copy) },
                            copyOriginal: { copy(item, with: recorder.copyOriginalLink) },
                            remove: { recorder.remove(item.id) }
                        )
                    }
                }
            }
        }
        .onScrollAreaHover(whileScrollable: isScrollable, onScrollAreaHover)
        .task(id: lastCopy) {
            guard lastCopy != nil, (try? await Task.sleep(for: .seconds(1))) != nil else { return }
            lastCopy = nil
        }
    }

    private func copy(_ item: ClipboardItem, with action: (ClipboardItem.ID) -> Bool) {
        lastCopy = action(item.id) ? Copy(item: item.id) : nil
    }
}

private struct ClipboardRow: View {
    let item: ClipboardItem
    let now: Date
    let isCopied: Bool
    let copy: () -> Void
    let copyOriginal: () -> Void
    let remove: () -> Void

    @State private var isHovered = false

    private var thumbnails: ClipboardThumbnails { .shared }
    private var text: PrayerTimeText { PlannerServices.shared.timeText }

    var body: some View {
        Button(action: copy) {
            HStack(spacing: 8) {
                icon
                VStack(alignment: .leading, spacing: 1) {
                    CopiedText(text: title)
                    details
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .lookSurface(isHovered ? .control : .card, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .contextMenu { menu }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(title)
        .accessibilityValue(spokenDetails)
        .accessibilityAction { copy() }
        .accessibilityActions { menu }
        .task(id: item.id) { await thumbnails.make(for: item) }
    }

    @ViewBuilder
    private var menu: some View {
        if item.originalLink != nil {
            Button("Copy original link", action: copyOriginal)
        }
        Button("Remove", action: remove)
    }

    @ViewBuilder
    private var icon: some View {
        if let thumbnail = thumbnails[item.id] {
            Image(decorative: thumbnail.image, scale: 2)
                .resizable()
                .frame(width: ClipboardThumbnail.pointSize.width, height: ClipboardThumbnail.pointSize.height)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            switch item.content {
            case .text: ItemIcon(name: "text.justify.leading")
            case .link: ItemIcon(name: "link")
            case .image: ItemIcon(name: "photo", width: ClipboardThumbnail.pointSize.width)
            }
        }
    }

    @ViewBuilder
    private var details: some View {
        HStack(spacing: 3) {
            if isCopied {
                Text("Copied")
                    .foregroundStyle(.look(.readable(.sakinaGreen)))
            } else {
                Text(appAndAge)
                if item.originalLink != nil {
                    Text(verbatim: "·")
                    CheckedText(text: "cleaned")
                }
            }
        }
        .font(.system(size: 9.5))
        .foregroundStyle(.look(.secondary))
        .lineLimit(1)
    }

    private var title: String {
        if let line = item.content.line { return line }
        guard let thumbnail = thumbnails[item.id] else { return String(localized: "Image") }
        return String(localized: "Image \(text.number(thumbnail.width)) × \(text.number(thumbnail.height))")
    }

    private var appAndAge: String {
        let age = text.age(now.timeIntervalSince(item.copiedAt))
            ?? String(localized: "clipboard.now", defaultValue: "now")
        guard let app = item.appName else { return age }
        return String(localized: "\("\u{2068}\(app)\u{2069}") · \(age)")
    }

    private var spokenDetails: String {
        if isCopied { return String(localized: "Copied") }
        guard item.originalLink != nil else { return appAndAge }
        return [appAndAge, String(localized: "cleaned")]
            .joined(separator: String(localized: "list.separator", defaultValue: ", "))
    }
}

private struct CleanedLinkPage: View {
    let controller: ClipboardController
    let turnOnHistory: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                PageTitle(text: "Clean links")
                if controller.isPaused {
                    Text("Paused. Links aren't cleaned.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.look(.secondary))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ResumeButton(controller: controller)
                } else {
                    Spacer(minLength: 0)
                }
                PageButton(icon: "clock.arrow.circlepath", title: "Turn on history", action: turnOnHistory)
            }
            .lineLimit(1)
            .frame(height: 22)
            ZStack {
                if let cleaned = controller.recorder.lastCleaned {
                    lastLink(cleaned)
                } else {
                    QuietText(text: "Removes tracking from links, with no internet use")
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func lastLink(_ cleaned: CleanedLink) -> some View {
        HStack(spacing: 8) {
            ItemIcon(name: "link")
            VStack(alignment: .leading, spacing: 2) {
                CopiedText(text: ClipboardContent.link(cleaned.link, title: nil).line ?? "")
                HStack(spacing: 6) {
                    CheckedText(text: "Link cleaned")
                    Text(PlannerServices.shared.timeText.trackers(cleaned.removedCount))
                        .foregroundStyle(.look(.secondary))
                }
                .font(.system(size: 10))
                .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            PageButton(icon: "arrow.uturn.backward", title: "Undo") { controller.recorder.undoLastCleaning() }
        }
        .padding(.horizontal, 10)
        .frame(height: 44)
        .lookSurface(.card, in: RoundedRectangle(cornerRadius: 9))
    }
}

private struct PageTitle: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(.look(.ink))
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
    }
}

private struct ResumeButton: View {
    let controller: ClipboardController

    var body: some View {
        PageButton(icon: "play.fill", title: "Resume") { controller.setPaused(false) }
    }
}

private struct PageButton: View {
    let icon: String
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 9.5, weight: .medium))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(.look(.ink))
            .padding(.horizontal, 11)
            .frame(height: 22)
            .lookSurface(.control, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

private struct ItemIcon: View {
    let name: String
    var width: CGFloat = 14

    var body: some View {
        Image(systemName: name)
            .font(.system(size: 11))
            .foregroundStyle(.look(.secondary))
            .frame(width: width)
            .accessibilityHidden(true)
    }
}

private struct CheckedText: View {
    let text: LocalizedStringKey

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "checkmark")
                .font(.system(size: 7.5, weight: .bold))
                .accessibilityHidden(true)
            Text(text)
        }
        .foregroundStyle(.look(.readable(.sakinaGreen)))
        .fixedSize()
    }
}

private struct CopiedText: View {
    let text: String

    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 11.5))
            .foregroundStyle(.look(.ink))
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, direction)
    }

    private var direction: LayoutDirection {
        switch TextDirection.firstStrong(in: text) {
        case .leftToRight: .leftToRight
        case .rightToLeft: .rightToLeft
        case nil: layoutDirection
        }
    }
}
