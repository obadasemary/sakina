import Defaults
import SakinaKit
import SwiftUI

struct ShortcutTilesSection: View {
    @Default(.shortcutTiles) private var tiles
    @Binding var editor: TileEditor?
    @State private var isChoosingApp = false

    private var runner: ShortcutRunner { .shared }
    private var text: PrayerTimeText { PlannerServices.shared.timeText }

    var body: some View {
        let shown = tiles.tiles
        Section {
            LabeledContent("Add shortcut") {
                HStack(spacing: 12) {
                    if !shown.isEmpty {
                        Text(text.progress(shown.count, of: ShortcutTiles.limit))
                    }
                    addMenu
                        .disabled(shown.count == ShortcutTiles.limit)
                }
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, tile in
                row(of: tile, at: index, count: shown.count)
            }
        } header: {
            Text(ToolsPage.shortcuts.title)
        }
    }

    private var addMenu: some View {
        Menu {
            Button("Shortcut") { editor = .shortcut }
            Button("App") { isChoosingApp = true }
            Button("Link") { editor = .link }
        } label: {
            Label("Add shortcut", systemImage: "plus")
        }
        .labelStyle(.iconOnly)
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .tint(.secondary)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Add shortcut")
        .accessibilityLabel("Add shortcut")
        .fileImporter(isPresented: $isChoosingApp, allowedContentTypes: [.application]) { result in
            if let url = try? result.get(), let identifier = KnownApp.identifier(at: url) {
                runner.addTile(KnownApp.name(at: url), .app(bundleIdentifier: identifier))
            }
        }
        .fileDialogDefaultDirectory(URL(filePath: "/Applications"))
    }

    private func row(of tile: ShortcutTile, at index: Int, count: Int) -> some View {
        let isMissing = runner.state(of: tile) == .missing
        return HStack(spacing: 12) {
            ShortcutTileIcon(action: tile.action, isMissing: isMissing, color: .secondary)
                .frame(width: 18, height: 18)
            Text(tile.name)
                .lineLimit(1)
                .tooltip(tile.name)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(isMissing ? "No longer exists" : tile.action.kind)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize()
            Group {
                RowButton(title: "Move up", icon: "chevron.up") { tiles.move(tile.id, by: -1) }
                    .disabled(index == 0)
                RowButton(title: "Move down", icon: "chevron.down") { tiles.move(tile.id, by: 1) }
                    .disabled(index == count - 1)
            }
            .accessibilityValue(text.progress(index + 1, of: count))
            RowButton(title: "Rename", icon: "pencil") { editor = .name(tile) }
            RowButton(title: "Remove", icon: "trash") {
                tiles.remove(tile.id)
                runner.forget(tile.id)
            }
        }
        .padding(.leading, 16)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tile.name)
    }
}

struct TileEditorSheet: View {
    let editor: TileEditor

    private var runner: ShortcutRunner { .shared }

    var body: some View {
        switch editor {
        case .shortcut: ShortcutPicker(runner: runner, add: runner.addTile)
        case .link: LinkEditor(add: runner.addTile)
        case .name(let tile): TileNameEditor(name: tile.name) { Defaults[.shortcutTiles].rename(tile.id, to: $0) }
        }
    }
}

private extension ShortcutRunner {
    func addTile(_ name: String, _ action: ShortcutTile.Action) {
        guard let name = name.trimmedOrNil,
              Defaults[.shortcutTiles].add(ShortcutTile(name: name, action: action))
        else { return }
        checkApps()
    }
}

enum TileEditor: Identifiable {
    case shortcut, link
    case name(ShortcutTile)

    var id: String {
        switch self {
        case .shortcut: "shortcut"
        case .link: "link"
        case .name(let tile): tile.id.uuidString
        }
    }
}

private struct ShortcutPicker: View {
    let runner: ShortcutRunner
    let add: (String, ShortcutTile.Action) -> Void

    @State private var search = ""
    @State private var chosenID: String?

    var body: some View {
        let found = found
        let chosen = found.first { $0.identifier == chosenID }
        EditorSheet(title: "Shortcut", canSave: chosen != nil) {
            if let chosen {
                add(chosen.name, .shortcut(identifier: chosen.identifier))
            }
        } fields: {
            TextField("Search", text: $search)
                .textFieldStyle(.roundedBorder)
            List(found, id: \.identifier, selection: $chosenID) { shortcut in
                Text(shortcut.name)
                    .lineLimit(1)
                    .tooltip(shortcut.name)
            }
            .listStyle(.bordered)
            .frame(height: 220)
            .overlay {
                if found.isEmpty {
                    note
                }
            }
        }
        .onAppear { runner.listShortcuts() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            runner.listShortcuts()
        }
    }

    @ViewBuilder
    private var note: some View {
        if runner.shortcuts != nil {
            Text("No shortcuts found")
                .foregroundStyle(.secondary)
        } else if runner.isListing {
            ProgressView()
                .controlSize(.small)
        } else {
            Text("Couldn't read your shortcuts")
                .foregroundStyle(.secondary)
        }
    }

    private var found: [SystemShortcut] {
        let all = (runner.shortcuts ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard let search = search.trimmedOrNil else { return all }
        return all.filter { $0.name.localizedStandardContains(search) }
    }
}

private struct LinkEditor: View {
    let add: (String, ShortcutTile.Action) -> Void

    @State private var address = ""
    @State private var chosenName: String?

    var body: some View {
        EditorSheet(title: "Link", canSave: link != nil && name.trimmedOrNil != nil) {
            if let link {
                add(name, .link(link))
            }
        } fields: {
            TextField("Link address", text: $address)
                .textFieldStyle(.roundedBorder)
            TextField("Name", text: shownName)
                .textFieldStyle(.roundedBorder)
        }
    }

    private var link: URL? {
        ShortcutTiles.link(from: address)
    }

    private var name: String {
        chosenName ?? link?.host(percentEncoded: false) ?? ""
    }

    private var shownName: Binding<String> {
        Binding {
            name
        } set: {
            if $0 != name {
                chosenName = $0
            }
        }
    }
}

private struct TileNameEditor: View {
    @State var name: String
    let save: (String) -> Void

    var body: some View {
        EditorSheet(title: "Rename", canSave: name.trimmedOrNil != nil) {
            save(name)
        } fields: {
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
        }
    }
}

struct ShortcutTileIcon: View {
    let action: ShortcutTile.Action
    let isMissing: Bool
    let color: Color

    var body: some View {
        Group {
            switch action {
            case .shortcut: Image(systemName: "bolt").foregroundStyle(color)
            case .app(let identifier): KnownAppIcon(id: identifier, isInstalled: !isMissing)
            case .link: Image(systemName: "link").foregroundStyle(color)
            }
        }
        .accessibilityHidden(true)
    }
}

private extension ShortcutTile.Action {
    var kind: LocalizedStringKey {
        switch self {
        case .shortcut: "Shortcut"
        case .app: "App"
        case .link: "Link"
        }
    }
}
