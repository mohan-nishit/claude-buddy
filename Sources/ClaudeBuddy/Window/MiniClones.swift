import AppKit
import QuartzCore

/// Small copies of the buddy, one per running subagent, standing in a row to its left. A new
/// subagent's mini pops out of the buddy's side with a poof; a finished one hops back in. Past
/// `maxShown`, a "+N" chip counts the rest.
///
/// A background subagent outlives its turn, so its mini stays out whatever the buddy shows, in a
/// quieter pose: swaying slowly instead of bobbing, with a small spinner over its head (faded
/// minis turned muddy on dark backgrounds). A mini whose subagent turns out to be a background one
/// (its turn ended) changes pose in place.
///
/// Each mini is the buddy's working pose, rendered once (`BuddyPreviews`) and moved by Core
/// Animation, like `BuddyMotion` and `BuddyEffects`, so a row of bobbing minis costs no CPU.
/// The host layer belongs to an unflipped view (y grows upwards); geometry is in buddy canvas
/// units (160×140, scaled by `s`), with x measured from the buddy canvas's left edge.
@MainActor
final class MiniClones {
    static let scale: CGFloat = 0.4
    static let maxShown = 3

    /// How far the row reaches left of the buddy canvas (with the chip), in canvas units.
    nonisolated static let reach: CGFloat = 150

    // Slot 0 stands just clear of the buddy's left side; each further slot one mini to the left.
    private static let firstSlotX: CGFloat = -4
    private static let slotStep: CGFloat = 47
    /// Mini canvas bottom: puts its feet on the buddy's ground line (y ≈ 134 of 140).
    private static let baseline: CGFloat = 6 * (1 - scale)
    /// Where minis leave and re-enter the buddy: low on its left side, behind the body.
    private static let portal = CGPoint(x: 30, y: 40)
    private static let travel: CFTimeInterval = 0.45

    private let host: CALayer
    private var minis: [String: CALayer] = [:]
    /// Keys of the minis in the background pose.
    private var background: Set<String> = []
    /// Keys of the minis on show, in slot order.
    private var shown: [String] = []
    private var chip: CALayer?
    private var character: BuddyCharacter?
    private var origin = CGPoint.zero
    private var s: CGFloat = 1
    private var contentsScale: CGFloat = 2

    init(host: CALayer) {
        self.host = host
    }

    /// Places the row for a new size or position of the buddy, rebuilding the minis in place.
    func layout(buddyFrame: CGRect, scale s: CGFloat, contentsScale: CGFloat) {
        origin = buddyFrame.origin
        self.s = s
        self.contentsScale = contentsScale
        rebuild()
    }

    /// Shows one mini per agent (oldest first), animating the ones that come and go.
    func update(agents: [SessionStore.RunningAgent], character: BuddyCharacter, animated: Bool = true) {
        let visible = agents.prefix(Self.maxShown).map(\.key)
        let wasBackground = background
        background = Set(agents.filter(\.isBackground).map(\.key))
        guard character == self.character else {
            self.character = character
            shown = visible
            rebuild()
            updateChip(extra: agents.count - visible.count, animated: false)
            return
        }

        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        CATransaction.setAnimationDuration(0.3)
        for key in shown where !visible.contains(key) {
            if let mini = minis.removeValue(forKey: key) { animated ? hopBack(mini) : mini.removeFromSuperlayer() }
        }
        for (slot, key) in visible.enumerated() {
            if let mini = minis[key] {
                mini.position = slotPosition(slot)   // implicit: slides into the freed slot
                if background.contains(key) != wasBackground.contains(key) {
                    style(mini, background: background.contains(key), slot: slot)
                }
            } else {
                let mini = makeMini(slot: slot, background: background.contains(key))
                minis[key] = mini
                if animated { popOut(mini) }
            }
        }
        shown = visible
        updateChip(extra: agents.count - visible.count, animated: animated)
        CATransaction.commit()
    }

    // MARK: - Building

    private func rebuild() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        minis.values.forEach { $0.removeFromSuperlayer() }
        minis = [:]
        for (slot, key) in shown.enumerated() {
            minis[key] = makeMini(slot: slot, background: background.contains(key))
        }
        chip?.removeFromSuperlayer()
        chip = nil
        CATransaction.commit()
    }

    private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: origin.x + x * s, y: origin.y + y * s)
    }

    /// Centre of the mini's canvas in a slot.
    private func slotPosition(_ slot: Int) -> CGPoint {
        point(Self.firstSlotX - CGFloat(slot) * Self.slotStep, Self.baseline + 70 * Self.scale)
    }

    /// A mini: its shadow, and the figure (which bobs) above it.
    private func makeMini(slot: Int, background: Bool) -> CALayer {
        let size = CGSize(width: 160 * Self.scale * s, height: 140 * Self.scale * s)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let container = CALayer()
        container.bounds = CGRect(origin: .zero, size: size)
        container.position = slotPosition(slot)

        // Shadow ellipse: centre (80, 135), 88×8 on the canvas, like the buddy's.
        let shadow = CALayer()
        shadow.bounds = CGRect(x: 0, y: 0, width: 88 * Self.scale * s, height: 8 * Self.scale * s)
        shadow.position = CGPoint(x: size.width / 2, y: 5 * Self.scale * s)
        shadow.cornerRadius = shadow.bounds.height / 2
        shadow.backgroundColor = NSColor.black.withAlphaComponent(0.16).cgColor
        container.addSublayer(shadow)

        let figure = CALayer()
        figure.frame = container.bounds
        if let character {
            let image = BuddyPreviews.image(for: character, state: .working, height: 140 * Self.scale * s)
            figure.contents = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
        figure.contentsGravity = .resize
        figure.name = "figure"
        container.addSublayer(figure)
        style(container, background: background, slot: slot)

        // Nearer minis in front of the ones further out.
        container.zPosition = -CGFloat(slot)
        host.addSublayer(container)
        return container
    }

    /// The working pose (bobbing) or the background one (swaying, under a spinner).
    private func style(_ mini: CALayer, background: Bool, slot: Int) {
        guard let figure = mini.sublayers?.first(where: { $0.name == "figure" }) else { return }
        figure.removeAnimation(forKey: "bob")
        figure.removeAnimation(forKey: "sway")
        mini.sublayers?.first { $0.name == "spinner" }?.removeFromSuperlayer()
        guard background else {
            bob(figure, delay: Double(slot) * 0.17)
            return
        }
        sway(figure, delay: Double(slot) * 0.4)
        let spinner = makeSpinner()
        spinner.position = CGPoint(x: mini.bounds.midX, y: mini.bounds.maxY + 3 * s)
        mini.addSublayer(spinner)
    }

    /// A gentle hop on the spot, out of step with the neighbours.
    private func bob(_ layer: CALayer, delay: CFTimeInterval) {
        let anim = CABasicAnimation(keyPath: "transform.translation.y")
        anim.fromValue = 0
        anim.toValue = 2.5 * s
        anim.duration = 0.42
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        anim.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay
        anim.fillMode = .backwards
        layer.add(anim, forKey: "bob")
    }

    /// A slow rock from side to side, for a mini working in the background.
    private func sway(_ layer: CALayer, delay: CFTimeInterval) {
        let anim = CABasicAnimation(keyPath: "transform.rotation.z")
        anim.fromValue = -0.05
        anim.toValue = 0.05
        anim.duration = 1.3
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        anim.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay
        anim.fillMode = .backwards
        layer.add(anim, forKey: "sway")
    }

    /// A small turning arc with a dark outline, readable on any background.
    private func makeSpinner() -> CALayer {
        let size = 13 * s
        let spinner = CALayer()
        spinner.name = "spinner"
        spinner.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        let ring = CGPath(ellipseIn: spinner.bounds.insetBy(dx: 2 * s, dy: 2 * s), transform: nil)
        for (color, width, end) in [(NSColor(white: 0, alpha: 0.45), 3.6, 1.0), (NSColor.white, 2.0, 0.7)] {
            let arc = CAShapeLayer()
            arc.frame = spinner.bounds
            arc.path = ring
            arc.fillColor = nil
            arc.strokeColor = color.cgColor
            arc.lineWidth = width * s
            arc.lineCap = .round
            arc.strokeStart = end == 1 ? 0 : 0.05
            arc.strokeEnd = end == 1 ? 0.75 : 0.7
            spinner.addSublayer(arc)
        }
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.fromValue = 0
        spin.toValue = -2 * Double.pi   // clockwise in an unflipped layer
        spin.duration = 1.1
        spin.repeatCount = .infinity
        spinner.add(spin, forKey: "spin")
        return spinner
    }

    // MARK: - Coming and going

    /// Scales up out of the buddy's side and arcs to its slot.
    private func popOut(_ mini: CALayer) {
        let start = point(Self.portal.x, Self.portal.y)
        let end = mini.position
        let apex = CGPoint(x: (start.x + end.x) / 2, y: max(start.y, end.y) + 16 * s)
        travel(mini, through: [start, apex, end], scales: [0.15, 0.8, 1.1, 1], opacities: [0, 1, 1, 1], key: "pop")
        poof(at: start)
    }

    /// Hops up and shrinks back into the buddy's side, then goes.
    private func hopBack(_ mini: CALayer) {
        let start = mini.presentation()?.position ?? mini.position
        let end = point(Self.portal.x, Self.portal.y)
        let apex = CGPoint(x: (start.x + end.x) / 2, y: max(start.y, end.y) + 22 * s)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { mini.removeFromSuperlayer() }
        mini.opacity = 0
        travel(mini, through: [start, apex, end], scales: [1, 1.05, 0.6, 0.15], opacities: [1, 1, 1, 0], key: "hop")
        CATransaction.commit()
    }

    private func travel(_ layer: CALayer, through points: [CGPoint], scales: [CGFloat], opacities: [Float], key: String) {
        let path = CGMutablePath()
        path.move(to: points[0])
        path.addQuadCurve(to: points[2], control: CGPoint(x: points[1].x, y: 2 * points[1].y - (points[0].y + points[2].y) / 2))
        let move = CAKeyframeAnimation(keyPath: "position")
        move.path = path
        let scale = CAKeyframeAnimation(keyPath: "transform.scale")
        scale.values = scales
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = opacities
        for anim in [scale, fade] { anim.keyTimes = [0, 0.45, 0.8, 1] }
        let group = CAAnimationGroup()
        group.animations = [move, scale, fade]
        group.duration = Self.travel
        group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(group, forKey: key)
    }

    /// A few soft white puffs that swell and fade where a mini comes out.
    private func poof(at center: CGPoint) {
        let cloud = CALayer()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { cloud.removeFromSuperlayer() }
        cloud.position = center
        cloud.zPosition = 1
        for (dx, dy, r) in [(-7.0, 2.0, 6.0), (6, 5, 7), (0, -5, 5.5), (-3, 9, 4.5), (9, -3, 4.5)] {
            let puff = CALayer()
            puff.bounds = CGRect(x: 0, y: 0, width: 2 * r * s, height: 2 * r * s)
            puff.cornerRadius = r * s
            puff.position = CGPoint(x: dx * s, y: dy * s)
            puff.backgroundColor = NSColor(white: 0.97, alpha: 0.95).cgColor
            puff.borderColor = NSColor(white: 0, alpha: 0.12).cgColor
            puff.borderWidth = 0.8 * s
            puff.opacity = 0
            let grow = CABasicAnimation(keyPath: "transform.scale")
            grow.fromValue = 0.3
            grow.toValue = 1.5
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 0]
            fade.keyTimes = [0, 0.25, 1]
            let group = CAAnimationGroup()
            group.animations = [grow, fade]
            group.duration = 0.5
            group.timingFunction = CAMediaTimingFunction(name: .easeOut)
            puff.add(group, forKey: "poof")
            cloud.addSublayer(puff)
        }
        host.addSublayer(cloud)
        CATransaction.commit()
    }

    // MARK: - "+N"

    /// A dark capsule left of the last mini, counting subagents past `maxShown`.
    private func updateChip(extra: Int, animated: Bool) {
        guard extra > 0 else {
            if let chip {
                self.chip = nil
                CATransaction.begin()
                CATransaction.setCompletionBlock { chip.removeFromSuperlayer() }
                chip.opacity = 0
                CATransaction.commit()
            }
            return
        }
        let isNew = chip == nil
        let chip = self.chip ?? makeChip()
        self.chip = chip
        guard let label = chip.sublayers?.first as? CATextLayer else { return }
        let fontSize = max(9, (10 * s).rounded())
        let base = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
        let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: fontSize) ?? base
        let text = NSAttributedString(string: "+\(extra)", attributes: [.font: font, .foregroundColor: NSColor.white])
        let textSize = text.size()
        let height = (fontSize + 7).rounded()
        let width = max(height, ceil(textSize.width) + 10)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        label.string = text
        chip.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        chip.cornerRadius = height / 2
        label.bounds = CGRect(x: 0, y: 0, width: width, height: ceil(textSize.height))
        label.position = CGPoint(x: width / 2, y: height / 2)
        let lastMini = slotPosition(Self.maxShown - 1)
        chip.position = CGPoint(x: lastMini.x - 21 * s - width / 2, y: point(0, Self.baseline + 24).y)
        CATransaction.commit()

        if isNew {
            host.addSublayer(chip)
            if animated {
                let grow = CABasicAnimation(keyPath: "transform.scale")
                grow.fromValue = 0.3
                grow.toValue = 1
                grow.duration = 0.3
                grow.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 1.6, 0.5, 1)
                chip.add(grow, forKey: "grow")
            }
        }
    }

    private func makeChip() -> CALayer {
        let chip = CALayer()
        chip.backgroundColor = NSColor(white: 0.22, alpha: 0.92).cgColor
        chip.borderColor = NSColor.white.cgColor
        chip.borderWidth = 1.5
        chip.zPosition = 2
        let label = CATextLayer()
        label.alignmentMode = .center
        label.contentsScale = contentsScale
        chip.addSublayer(label)
        return chip
    }
}
