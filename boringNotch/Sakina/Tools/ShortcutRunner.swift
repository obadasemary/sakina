import AppKit
import Defaults
import Observation
import SakinaKit

struct TileOpener {
    static let system = TileOpener(
        findApp: { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) },
        openApp: { (try? await NSWorkspace.shared.openApplication(at: $0, configuration: .init())) != nil },
        openLink: { NSWorkspace.shared.open($0) }
    )

    let findApp: @MainActor (String) -> URL?
    let openApp: @MainActor (URL) async -> Bool
    let openLink: @MainActor (URL) -> Bool
}

@MainActor
@Observable
final class ShortcutRunner {
    static let shared = ShortcutRunner()

    enum State {
        case ready, running, failed, missing
    }

    private(set) var shortcuts: [SystemShortcut]?
    private(set) var isListing = false

    private let tool: URL
    private let opener: TileOpener
    private let listingLimit: TimeInterval
    private var results: [ShortcutTile.ID: State] = [:]
    private var missingApps: Set<String> = []

    init(
        tool: URL = URL(filePath: "/usr/bin/shortcuts"), opener: TileOpener = .system, listingLimit: TimeInterval = 20
    ) {
        self.tool = tool
        self.opener = opener
        self.listingLimit = listingLimit
    }

    func state(of tile: ShortcutTile) -> State {
        let result = results[tile.id]
        return result != .running && isMissing(tile.action) ? .missing : result ?? .ready
    }

    func run(_ tile: ShortcutTile) {
        guard [.ready, .failed].contains(state(of: tile)) else { return }
        results[tile.id] = .running
        Task {
            let isDone = await perform(tile.action)
            guard results[tile.id] == .running else { return }
            results[tile.id] = isDone ? nil : .failed
        }
    }

    func forget(_ id: ShortcutTile.ID) {
        results[id] = nil
    }

    func check() {
        checkApps()
        if Defaults[.shortcutTiles].tiles.contains(where: \.action.isShortcut) {
            listShortcuts()
        }
    }

    func checkApps() {
        missingApps = Set(Defaults[.shortcutTiles].tiles.compactMap { tile in
            guard case .app(let identifier) = tile.action, opener.findApp(identifier) == nil else { return nil }
            return identifier
        })
    }

    func listShortcuts() {
        guard !isListing else { return }
        isListing = true
        Task {
            let output = await CommandLineTool.output(of: tool, ["list", "--show-identifiers"], within: listingLimit)
            shortcuts = output.map(SystemShortcut.list)
            isListing = false
        }
    }

    private func isMissing(_ action: ShortcutTile.Action) -> Bool {
        switch action {
        case .shortcut(let identifier): shortcuts.map { !$0.contains { $0.identifier == identifier } } ?? false
        case .app(let identifier): missingApps.contains(identifier)
        case .link: false
        }
    }

    private func perform(_ action: ShortcutTile.Action) async -> Bool {
        switch action {
        case .shortcut(let identifier):
            return await CommandLineTool.run(tool, ["run", identifier])
        case .app(let identifier):
            guard let app = opener.findApp(identifier) else { return false }
            return await opener.openApp(app)
        case .link(let link):
            return opener.openLink(link)
        }
    }
}

private enum CommandLineTool {
    private static let stoppingTime: TimeInterval = 1

    static func run(_ tool: URL, _ arguments: [String]) async -> Bool {
        let process = process(tool, arguments, output: FileHandle.nullDevice)
        return await withCheckedContinuation { continuation in
            process.terminationHandler = { continuation.resume(returning: $0.hasSucceeded) }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: false)
            }
        }
    }

    static func output(of tool: URL, _ arguments: [String], within limit: TimeInterval) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: read(tool, arguments, within: limit))
            }
        }
    }

    private static func read(_ tool: URL, _ arguments: [String], within limit: TimeInterval) -> String? {
        let deadline = DispatchTime.now() + limit
        let pipe = Pipe()
        let process = process(tool, arguments, output: pipe)
        let exit = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in exit.signal() }
        guard (try? process.run()) != nil else { return nil }
        guard let data = bytes(from: pipe.fileHandleForReading.fileDescriptor, until: deadline),
              exit.wait(timeout: deadline) == .success
        else {
            process.terminate()
            if exit.wait(timeout: .now() + stoppingTime) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
            }
            return nil
        }
        return process.hasSucceeded ? String(decoding: data, as: UTF8.self) : nil
    }

    static func bytes(from file: Int32, until deadline: DispatchTime) -> Data? {
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 65_536)
        while true {
            let now = DispatchTime.now()
            guard now < deadline else { return nil }
            var event = pollfd(fd: file, events: Int16(POLLIN), revents: 0)
            let milliseconds = (deadline.uptimeNanoseconds - now.uptimeNanoseconds) / 1_000_000 + 1
            let isReady = poll(&event, 1, Int32(clamping: milliseconds))
            let count = isReady > 0 ? Darwin.read(file, &buffer, buffer.count) : Int(isReady)
            if count > 0 {
                data.append(contentsOf: buffer[..<count])
            } else if isReady > 0, count == 0 {
                return data
            } else if count < 0, errno != EINTR {
                return nil
            }
        }
    }

    private static func process(_ tool: URL, _ arguments: [String], output: Any) -> Process {
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        return process
    }
}

private extension Process {
    var hasSucceeded: Bool {
        terminationReason == .exit && terminationStatus == 0
    }
}

private extension ShortcutTile.Action {
    var isShortcut: Bool {
        if case .shortcut = self { true } else { false }
    }
}
