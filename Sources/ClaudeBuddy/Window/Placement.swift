import AppKit

/// Where the buddy sits: where you dragged it, or a corner of the screen.
enum Placement: String, CaseIterable, Identifiable {
    case free, bottomRight, bottomLeft, topRight, topLeft

    var id: String { rawValue }
    var label: String {
        switch self {
        case .free: "Stay Where I Put It"
        case .bottomRight: "Bottom Right"
        case .bottomLeft: "Bottom Left"
        case .topRight: "Top Right"
        case .topLeft: "Top Left"
        }
    }
}

/// Window geometry, kept free of AppKit state so it can be tested. Frames are in AppKit screen
/// coordinates (origin at the bottom left of the primary screen, y grows upwards).
enum PlacementMath {
    static let margin: CGFloat = 16

    /// The panel's frame (`size` includes the mini clones' room and the bubble area) in a corner of
    /// `visible`. The right corners keep a margin; on the left the minis' room, at the window's left,
    /// is margin enough. At the top, the bubble area keeps the buddy clear of the menu bar.
    /// `.free` has no corner of its own: it starts at the bottom right.
    static func cornerFrame(_ placement: Placement, size: NSSize, visible: NSRect) -> NSRect {
        let left = placement == .bottomLeft || placement == .topLeft
        let top = placement == .topRight || placement == .topLeft
        let x = left ? visible.minX : visible.maxX - margin - size.width
        let y = top ? visible.maxY - size.height : visible.minY + margin
        return NSRect(origin: NSPoint(x: x, y: y), size: size)
    }

    /// The index of the screen `rect` overlaps most, if it overlaps any.
    static func screenIndex(for rect: NSRect, in frames: [NSRect]) -> Int? {
        let overlaps = frames.map { frame -> CGFloat in
            let common = frame.intersection(rect)
            return common.isNull ? 0 : common.width * common.height
        }
        guard let best = overlaps.indices.max(by: { overlaps[$0] < overlaps[$1] }), overlaps[best] > 0 else { return nil }
        return best
    }

    /// Keeps the buddy findable after a display goes away: a `column` (the buddy, without its bubble
    /// area) whose middle is still on a screen stays put; otherwise it moves fully inside the visible
    /// frame of the nearest screen, with `headroom` above it for the bubble.
    static func rescued(_ column: NSRect, headroom: CGFloat, screens: [(frame: NSRect, visible: NSRect)]) -> NSRect {
        let middle = NSPoint(x: column.midX, y: column.midY)
        guard !screens.isEmpty, !screens.contains(where: { $0.frame.contains(middle) }) else { return column }
        let distances = screens.map { distance(from: middle, to: $0.visible) }
        let visible = screens[distances.indices.min { distances[$0] < distances[$1] }!].visible
        var rect = column
        rect.origin.x = min(max(rect.minX, visible.minX), visible.maxX - rect.width)
        rect.origin.y = min(max(rect.minY, visible.minY), visible.maxY - headroom - rect.height)
        return rect
    }

    /// Whether the frontmost window over `screen` covers all of it: a full-screen app or a slideshow.
    /// `windows` are front to back.
    static func isCovered(_ screen: NSRect, by windows: [NSRect]) -> Bool {
        guard let front = windows.first(where: { !$0.intersection(screen).isEmpty }) else { return false }
        return front.contains(screen.insetBy(dx: 1, dy: 1))
    }

    /// AppKit coordinates for Core Graphics window bounds (origin at the top left of the primary screen).
    static func appKitRect(_ bounds: CGRect, primaryHeight: CGFloat) -> NSRect {
        NSRect(x: bounds.minX, y: primaryHeight - bounds.maxY, width: bounds.width, height: bounds.height)
    }

    private static func distance(from point: NSPoint, to rect: NSRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return (dx * dx + dy * dy).squareRoot()
    }
}
