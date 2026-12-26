import AppKit
import KeyboardShortcuts
import SakinaKit
import SwiftUI

extension KeyboardShortcuts.Name {
    static let newTask = Self("newTask")
}

@MainActor
final class TaskEntryPanel: NSPanel {
    private static let gapUnderNotch: CGFloat = 8
    private static var current: TaskEntryPanel?
    private static let followScreenLock: Void = ScreenLock.shared.onChange { isLocked in
        if isLocked {
            current?.orderOut(nil)
        } else {
            current?.returnAfterLock()
        }
    }

    private let entry: TaskEntry

    static func show(_ draft: TaskDraft, editing task: PlannedTask? = nil, on screen: NSScreen?) {
        guard !ScreenLock.shared.isLocked else { return }
        _ = followScreenLock
        if current?.entry.hasChanges != true {
            current?.close()
            current = TaskEntryPanel(TaskEntry(draft, editing: task, services: .shared))
        }
        current?.place(on: screen)
        current?.makeKeyAndOrderFront(nil)
    }

    init(_ entry: TaskEntry) {
        self.entry = entry
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        LookState.shared.refresh()
        let palette = LookState.shared.palette
        appearance = NSAppearance(named: palette.isLight ? .aqua : .darkAqua)
        title = entry.task?.name ?? String(localized: "New task")
        let content = NSHostingController(rootView: TaskEntryView(entry: entry, palette: palette))
        contentViewController = content
        setContentSize(content.view.fittingSize)
        entry.onFinish = { [weak self] in self?.close() }
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, firstResponder is NSDatePicker {
            makeFirstResponder(nil)
        }
        super.sendEvent(event)
    }

    override func keyDown(with event: NSEvent) {
        switch event.charactersIgnoringModifiers {
        case "\r", "\u{3}": entry.save()
        case "\u{1B}": close()
        default: super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    override func close() {
        super.close()
        if Self.current === self {
            Self.current = nil
        }
    }

    private func returnAfterLock() {
        if !NSScreen.screens.contains(where: { $0.frame.intersects(frame) }) {
            place(on: nil)
        }
        orderFrontRegardless()
    }

    private func place(on screen: NSScreen?) {
        let pointer = NSEvent.mouseLocation
        guard let screen = screen ?? NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? .main else { return }
        setFrameTopLeftPoint(NSPoint(
            x: screen.frame.midX - frame.width / 2,
            y: screen.frame.maxY - openNotchSize.height - Self.gapUnderNotch
        ))
    }
}
