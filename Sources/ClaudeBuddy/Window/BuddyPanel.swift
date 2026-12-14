import AppKit

/// Borderless, transparent, always-on-top panel that never takes focus and lives on every Space.
final class BuddyPanel: NSPanel {
    private var dragAnchor: (mouse: NSPoint, origin: NSPoint)?
    var onMoved: ((NSPoint) -> Void)?

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func dragChanged() {
        let mouse = NSEvent.mouseLocation
        if dragAnchor == nil { dragAnchor = (mouse, frame.origin) }
        guard let anchor = dragAnchor else { return }
        setFrameOrigin(NSPoint(x: anchor.origin.x + mouse.x - anchor.mouse.x,
                               y: anchor.origin.y + mouse.y - anchor.mouse.y))
    }

    func dragEnded() {
        dragAnchor = nil
        onMoved?(frame.origin)
    }
}
