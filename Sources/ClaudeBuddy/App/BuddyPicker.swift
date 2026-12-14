import AppKit
import SwiftUI

/// Static renderings of each buddy, made once from `BuddyView` and kept, so neither opening the menu
/// nor showing mini clones ever re-renders SwiftUI: the picker's previews (the `.finished` pose)
/// and the mini clones' working pose (`MiniClones`), at each size asked for.
@MainActor
enum BuddyPreviews {
    static let height: CGFloat = 56
    private struct Key: Hashable {
        let character: BuddyCharacter
        let state: BuddyState
        let height: CGFloat
    }
    private static var cache: [Key: NSImage] = [:]

    /// The picker preview.
    static func image(for character: BuddyCharacter) -> NSImage {
        image(for: character, state: .finished, height: height)
    }

    /// `character` in `state`'s static pose, `height` points tall (the full 160×140 canvas).
    /// Mini clones (`.working`) leave out the typing dots.
    static func image(for character: BuddyCharacter, state: BuddyState, height: CGFloat) -> NSImage {
        let key = Key(character: character, state: state, height: height)
        if let image = cache[key] { return image }
        let size = NSSize(width: height * 160 / 140, height: height)
        let renderer = ImageRenderer(content: BuddyView(character: character, state: state, height: height,
                                                        animated: false, showsEffects: state != .working))
        renderer.scale = 2
        let image = renderer.cgImage.map { NSImage(cgImage: $0, size: size) } ?? NSImage(size: size)
        cache[key] = image
        return image
    }

    /// Renders every preview ahead of time, so the first menu opens without a hitch.
    static func warm() {
        for character in BuddyCharacter.allCases { _ = image(for: character) }
    }
}

/// The Buddy ▸ submenu's only item: a grid of preview tiles, one per buddy, with the current one
/// ringed. Clicking a tile picks that buddy and closes the menu. Plain AppKit, so hover and clicks
/// work inside menu tracking without the app ever taking focus.
final class BuddyPickerView: NSView {
    static let columns = 6
    private static let padding: CGFloat = 10
    private static let spacing: CGFloat = 4

    init(selected: BuddyCharacter, onPick: @escaping (BuddyCharacter) -> Void) {
        let characters = BuddyCharacter.allCases
        let columns = min(Self.columns, characters.count)
        let rows = (characters.count + columns - 1) / columns
        let tile = BuddyTile.size, pad = Self.padding, gap = Self.spacing
        super.init(frame: NSRect(x: 0, y: 0,
                                 width: pad * 2 + CGFloat(columns) * tile.width + CGFloat(columns - 1) * gap,
                                 height: pad * 2 + CGFloat(rows) * tile.height + CGFloat(rows - 1) * gap))
        for (i, character) in characters.enumerated() {
            let view = BuddyTile(character: character, selected: character == selected) { [weak self] in
                self?.closeMenu()
                onPick(character)
            }
            view.frame.origin = NSPoint(x: pad + CGFloat(i % columns) * (tile.width + gap),
                                        y: pad + CGFloat(i / columns) * (tile.height + gap))
            addSubview(view)
        }
        setAccessibilityRole(.group)
        setAccessibilityLabel("Buddies")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    /// Dismisses the whole menu, not just this submenu.
    private func closeMenu() {
        guard var menu = enclosingMenuItem?.menu else { return }
        while let parent = menu.supermenu { menu = parent }
        menu.cancelTracking()
    }
}

/// One buddy in the picker: preview over its short name, highlighted on hover, ringed when selected.
private final class BuddyTile: NSView {
    static let size = NSSize(width: 94, height: 90)

    private let character: BuddyCharacter
    private let selected: Bool
    private let onPick: () -> Void
    private var hovered = false { didSet { needsDisplay = true } }

    init(character: BuddyCharacter, selected: Bool, onPick: @escaping () -> Void) {
        self.character = character
        self.selected = selected
        self.onPick = onPick
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        toolTip = character.displayName
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(character.displayName)
        setAccessibilitySelected(selected)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    /// "Mochi the dumpling" fits a tile as "Mochi"; "The Flash" stays whole. A full name too wide
    /// for the tile drops to the first name ("Sherlock Holmes" → "Sherlock"); the tooltip keeps it all.
    private var shortName: String {
        let name = character.displayName
        let short = name.range(of: " the ").map { String(name[..<$0.lowerBound]) } ?? name
        let width = (short as NSString).size(withAttributes: [.font: Self.nameFont(selected: selected)]).width
        // The label is 8 points narrower than the tile; up to 2 points over still fits, drawn slightly tighter.
        guard width > Self.size.width - 6, let first = short.split(separator: " ").first else { return short }
        return String(first)
    }

    private static func nameFont(selected: Bool) -> NSFont {
        NSFont.systemFont(ofSize: 11, weight: selected ? .semibold : .regular)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }

    // Act on mouse-up only, like menu items: a press that started on "Buddy" and slid here still counts.
    override func mouseUp(with event: NSEvent) {
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        onPick()
    }

    override func accessibilityPerformPress() -> Bool {
        onPick()
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        effectiveAppearance.performAsCurrentDrawingAppearance { drawTile() }
    }

    private func drawTile() {
        let card = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 10, yRadius: 10)
        let accent = NSColor.controlAccentColor
        if selected {
            accent.withAlphaComponent(hovered ? 0.24 : 0.16).setFill()
        } else {
            NSColor.labelColor.withAlphaComponent(hovered ? 0.12 : 0.045).setFill()
        }
        card.fill()
        if selected {
            accent.setStroke()
            card.lineWidth = 2
            card.stroke()
        }

        let image = BuddyPreviews.image(for: character)
        image.draw(in: NSRect(x: (bounds.width - image.size.width) / 2, y: 8,
                              width: image.size.width, height: image.size.height),
                   from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)

        let style = NSMutableParagraphStyle()
        style.alignment = .center
        style.lineBreakMode = .byTruncatingTail
        style.allowsDefaultTighteningForTruncation = true
        let name = NSAttributedString(string: shortName, attributes: [
            .font: Self.nameFont(selected: selected),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: style,
        ])
        name.draw(with: NSRect(x: 4, y: bounds.height - 22, width: bounds.width - 8, height: 16),
                  options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        if selected { drawCheckBadge(accent) }
    }

    /// A small accent disc with a tick, top right, so the choice reads even at a glance.
    private func drawCheckBadge(_ accent: NSColor) {
        let disc = NSRect(x: bounds.width - 21, y: 5, width: 16, height: 16)
        accent.setFill()
        NSBezierPath(ovalIn: disc).fill()
        let tick = NSBezierPath()
        tick.move(to: NSPoint(x: disc.minX + 4.4, y: disc.midY + 0.3))
        tick.line(to: NSPoint(x: disc.minX + 7, y: disc.midY + 2.9))
        tick.line(to: NSPoint(x: disc.maxX - 4, y: disc.midY - 2.8))
        tick.lineWidth = 1.8
        tick.lineCapStyle = .round
        tick.lineJoinStyle = .round
        NSColor.white.setStroke()
        tick.stroke()
    }
}
