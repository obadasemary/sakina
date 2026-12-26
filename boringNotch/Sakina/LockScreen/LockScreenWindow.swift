import AppKit
import Defaults
import SwiftUI

final class LockScreenWindow: NSPanel {
    private static let width: CGFloat = 640

    init(display: LockScreenDisplay, item: LockScreenItemModel) {
        let frame = display.frame
        super.init(
            contentRect: NSRect(
                x: frame.midX - Self.width / 2, y: frame.maxY - display.notchSize.height,
                width: Self.width, height: display.notchSize.height
            ),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = true
        canBecomeVisibleWithoutLogin = true
        level = .mainMenu + 3
        appearance = NSAppearance(named: .darkAqua)
        collectionBehavior = [.fullScreenAuxiliary, .stationary, .canJoinAllSpaces, .ignoresCycle]
        sharingType = Defaults[.hideFromScreenRecording] ? .none : .readOnly
        let view = NSHostingView(rootView: LockScreenContent(model: item, display: display))
        view.sizingOptions = []
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

private struct LockScreenContent: View {
    let model: LockScreenItemModel
    let display: LockScreenDisplay

    var body: some View {
        if let item = model.item {
            LockScreenView(item: item, display: display)
        }
    }
}
