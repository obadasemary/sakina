import AppKit
import Defaults
import SakinaKit
import SwiftUI

struct ToolsSettingsView: View {
    @ObservedObject private var navigation = SettingsNavigation.shared
    @State private var editor: TileEditor?

    private var controller: ClipboardController { .shared }

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                ClipboardAccessSection(controller: controller)
                ClipboardSettingsSection(controller: controller)
                NeverRecordSection()
                SecretsSection(controller: controller)
                ShortcutTilesSection(editor: $editor)
                    .id(SettingsNavigation.ScrollTarget.shortcuts)
            }
            .onAppear(perform: refresh)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                refresh()
            }
            .accentColor(.effectiveAccent)
            .navigationTitle("Tools")
            .onChange(of: navigation.scrollTarget, initial: true) {
                guard let target = navigation.scrollTarget else { return }
                Task {
                    proxy.scrollTo(target, anchor: .top)
                    navigation.clearScrollTarget()
                }
            }
            .sheet(item: $editor, content: TileEditorSheet.init)
        }
    }

    private func refresh() {
        controller.refreshAccess()
        ShortcutRunner.shared.check()
    }
}

private struct ClipboardAccessSection: View {
    let controller: ClipboardController

    var body: some View {
        Group {
            switch controller.access {
            case .allowed:
                EmptyView()
            case .willAsk:
                Section {
                    Text("macOS will ask before Sakina reads what you copy. Choose Always Allow.")
                }
            case .blocked:
                Section {
                    LabeledContent("macOS is blocking Sakina from reading what you copy.") {
                        Button("Open System Settings", action: PrivacySettings.openClipboard)
                    }
                }
            }
        }
    }
}

private struct ClipboardSettingsSection: View {
    @Default(.recordsClipboard) private var recordsClipboard
    @Default(.cleansLinks) private var cleansLinks
    @Default(.clipboardLifetime) private var lifetime

    let controller: ClipboardController

    var body: some View {
        Section {
            Toggle("Clipboard history", isOn: recordsHistory)
            Toggle(isOn: cleansCopiedLinks) {
                Text("Clean links")
                Text("Replaces the copied link with one without utm, fbclid and similar.")
            }
            if controller.isPaused, recordsClipboard || cleansLinks {
                Text(recordsClipboard ? "Paused. New copies aren't recorded." : "Paused. Links aren't cleaned.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Picker("Remember for", selection: $lifetime) {
                ForEach(ClipboardLifetime.allCases, id: \.self) { lifetime in
                    Text(lifetime.title).tag(lifetime)
                }
            }
        } header: {
            Text("Clipboard")
        }
    }

    private var recordsHistory: Binding<Bool> {
        Binding {
            recordsClipboard
        } set: {
            recordsClipboard = $0
            if $0 {
                controller.setPaused(false)
            }
        }
    }

    private var cleansCopiedLinks: Binding<Bool> {
        Binding {
            cleansLinks
        } set: {
            cleansLinks = $0
            if $0, !recordsClipboard {
                controller.setPaused(false)
            }
        }
    }
}

private extension ClipboardLifetime {
    var title: LocalizedStringKey {
        switch self {
        case .hour: "1 hour"
        case .day: "1 day"
        case .untilQuit: "Until Sakina quits"
        }
    }
}

private struct NeverRecordSection: View {
    @Default(.neverRecordApps) private var identifiers
    @State private var isChoosing = false

    var body: some View {
        Section {
            LabeledContent("Never record from") {
                RowButton(title: "Add", icon: "plus") { isChoosing = true }
                    .fileImporter(
                        isPresented: $isChoosing, allowedContentTypes: [.application], allowsMultipleSelection: true
                    ) { result in
                        if let urls = try? result.get() {
                            identifiers.formUnion(urls.compactMap(KnownApp.identifier))
                        }
                    }
                    .fileDialogDefaultDirectory(URL(filePath: "/Applications"))
            }
            ForEach(apps) { app in
                HStack(spacing: 8) {
                    KnownAppIcon(id: app.id, isInstalled: app.isInstalled)
                        .frame(width: 18, height: 18)
                        .accessibilityHidden(true)
                    Text(app.name)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    RowButton(title: "Remove", icon: "trash") { identifiers.remove(app.id) }
                }
                .padding(.leading, 16)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(app.name)
            }
        }
    }

    private var apps: [KnownApp] {
        identifiers.map(KnownApp.init).sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }
}

struct KnownApp: Identifiable {
    let id: String
    let name: String
    let isInstalled: Bool

    init(id: String) {
        self.id = id
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
        isInstalled = url != nil
        if id == ClipboardFilter.passwordsMenuBar {
            name = String(localized: "Passwords menu bar")
        } else if let url {
            name = Self.name(at: url)
        } else {
            name = ClipboardFilter.defaultAppNames[id] ?? id
        }
    }

    static func name(at url: URL) -> String {
        let name = FileManager.default.displayName(atPath: url.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    static func identifier(at url: URL) -> String? {
        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }
        return Bundle(url: url)?.bundleIdentifier
    }
}

struct KnownAppIcon: View {
    let id: String
    let isInstalled: Bool

    var body: some View {
        if isInstalled {
            AppIcon(for: id)
                .resizable()
        } else {
            Image(systemName: "app.dashed")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
        }
    }
}

private struct SecretsSection: View {
    @Default(.skipsSecrets) private var skipsSecrets

    let controller: ClipboardController

    var body: some View {
        let recorder = controller.recorder
        let isEmpty = recorder.history.items.isEmpty && recorder.lastCleaned == nil
        Section {
            Toggle(isOn: $skipsSecrets) {
                Text("Skip what looks secret")
                Text("Card numbers and secret keys. No app can recognize every password.")
            }
            Button("Clear history now", role: .destructive, action: recorder.clearAll)
                .foregroundStyle(isEmpty ? Color.secondary : .red)
                .disabled(isEmpty)
        }
    }
}
