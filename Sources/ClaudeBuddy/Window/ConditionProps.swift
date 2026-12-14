import AppKit
import QuartzCore

/// The Mac condition props (`MacCondition`) as Core Animation layers, shared by every buddy: none
/// is drawn by a body. The coffee cup, battery and no-signal sign stand on the ground right of the
/// buddy, clear of the mini clones on its left and the badge and dots above; the sweat drop sits
/// beside the buddy's left eye (from its spec), so it lands on the head of any buddy, packs included.
///
/// Like `BuddyEffects`, loops are Core Animation (no CPU), and the layers' resting values are a
/// sensible still, which the snapshots draw. The host is an unflipped layer the size of the
/// buddy's 160×140 canvas (scaled by `s`); positions are in canvas units, y from the top.
@MainActor
final class ConditionProps {
    private let host: CALayer
    private var key: String?

    init(host: CALayer) {
        self.host = host
    }

    /// Shows `condition`'s prop (or none), fading it in when it changes.
    func show(_ condition: MacCondition?, character: BuddyCharacter, scale s: CGFloat, contentsScale: CGFloat,
              animated: Bool = true) {
        let key = "\(condition.map { "\($0.rawValue)" } ?? "none")|\(character.id)|\(s)|\(contentsScale)"
        guard key != self.key else { return }
        self.key = key
        host.sublayers = nil
        guard let condition else { return }
        let c = Canvas(s: s)
        let prop: CALayer = switch condition {
        case .awake: Self.coffee(c, animated: animated)
        case .lowBattery: Self.battery(c, animated: animated)
        case .offline: Self.noSignal(c, animated: animated)
        case .hot: Self.sweat(c, near: character.spec.leftEye, animated: animated)
        }
        Self.setContentsScale(prop, contentsScale)
        if animated {
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0
            fade.toValue = 1
            fade.duration = 0.3
            prop.add(fade, forKey: "appear")
        }
        host.addSublayer(prop)
    }

    // MARK: Geometry

    private struct Canvas {
        let s: CGFloat
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: (140 - y) * s) }
        /// A canvas rectangle (top-left x, y; width, height) in layer coordinates.
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * s, y: (140 - y - h) * s, width: w * s, height: h * s)
        }
    }

    /// Where the ground props stand: right of the buddy, on its ground line.
    private static let groundX: CGFloat = 146
    private nonisolated static let ink = NSColor(red: 0.30, green: 0.24, blue: 0.22, alpha: 1).cgColor

    private static func setContentsScale(_ layer: CALayer, _ scale: CGFloat) {
        layer.contentsScale = scale
        layer.sublayers?.forEach { setContentsScale($0, scale) }
    }

    private static func container(_ c: Canvas) -> CALayer {
        let layer = CALayer()
        layer.frame = CGRect(x: 0, y: 0, width: 160 * c.s, height: 140 * c.s)
        return layer
    }

    private static func shape(_ path: CGPath, fill: CGColor?, stroke: CGColor? = ink, width: CGFloat = 1.4, _ c: Canvas) -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.frame = CGRect(x: 0, y: 0, width: 160 * c.s, height: 140 * c.s)
        layer.path = path
        layer.fillColor = fill
        layer.strokeColor = stroke
        layer.lineWidth = width * c.s
        layer.lineCap = .round
        layer.lineJoin = .round
        return layer
    }

    private static func now(_ layer: CALayer) -> CFTimeInterval { layer.convertTime(CACurrentMediaTime(), from: nil) }

    // MARK: Props

    /// A small mug of coffee on a saucer, steaming: the Mac is being kept awake.
    private static func coffee(_ c: Canvas, animated: Bool) -> CALayer {
        let x = groundX, s = c.s
        let prop = container(c)
        let saucer = shape(CGPath(ellipseIn: c.rect(x - 12, 130.5, 24, 4.5), transform: nil),
                           fill: NSColor(white: 0.93, alpha: 1).cgColor, c)
        let handle = shape(CGPath(ellipseIn: c.rect(x + 3.5, 119, 8, 8), transform: nil), fill: nil, width: 2.2, c)
        handle.strokeColor = NSColor(red: 0.85, green: 0.42, blue: 0.30, alpha: 1).cgColor
        let mugRect = c.rect(x - 7, 115, 14, 17)
        let mug = shape(CGPath(roundedRect: mugRect, cornerWidth: 3 * s, cornerHeight: 3 * s, transform: nil),
                        fill: NSColor(red: 0.95, green: 0.50, blue: 0.36, alpha: 1).cgColor, c)
        let band = shape(CGPath(rect: c.rect(x - 7, 121.5, 14, 2.5), transform: nil),
                         fill: NSColor(white: 1, alpha: 0.85).cgColor, stroke: nil, c)
        let coffee = shape(CGPath(ellipseIn: c.rect(x - 5.8, 114.6, 11.6, 3), transform: nil),
                           fill: NSColor(red: 0.42, green: 0.25, blue: 0.16, alpha: 1).cgColor, stroke: nil, c)
        for layer in [saucer, handle, mug, band, coffee] { prop.addSublayer(layer) }

        // Two wisps of steam, rising and fading in turn.
        let start = now(prop)
        for (i, dx) in [-2.5, 2.5].enumerated() {
            let path = CGMutablePath()
            path.move(to: c.point(x + dx, 112))
            path.addCurve(to: c.point(x + dx, 100), control1: c.point(x + dx - 3.5, 108), control2: c.point(x + dx + 3.5, 104))
            let wisp = shape(path, fill: nil, stroke: NSColor(white: 0.55, alpha: 1).cgColor, width: 1.6, c)
            wisp.opacity = 0.6
            if animated {
                let rise = CABasicAnimation(keyPath: "transform.translation.y")
                rise.fromValue = -2 * s
                rise.toValue = 5 * s
                let fade = CAKeyframeAnimation(keyPath: "opacity")
                fade.values = [0, 0.7, 0]
                fade.keyTimes = [0, 0.4, 1]
                let group = CAAnimationGroup()
                group.animations = [rise, fade]
                group.duration = 2.8
                group.repeatCount = .infinity
                group.beginTime = start + Double(i) * 1.4
                group.fillMode = .backwards
                wisp.add(group, forKey: "steam")
            }
            prop.addSublayer(wisp)
        }
        return prop
    }

    /// A battery with a red sliver left, blinking.
    private static func battery(_ c: Canvas, animated: Bool) -> CALayer {
        let x = groundX - 10, s = c.s
        let prop = container(c)
        let body = c.rect(x, 120, 19, 12)
        let shell = shape(CGPath(roundedRect: body, cornerWidth: 3 * s, cornerHeight: 3 * s, transform: nil),
                          fill: NSColor(white: 0.98, alpha: 1).cgColor, width: 1.6, c)
        let nub = shape(CGPath(roundedRect: c.rect(x + 19.6, 123.5, 2.6, 5), cornerWidth: 1 * s, cornerHeight: 1 * s, transform: nil),
                        fill: ink, stroke: nil, c)
        let red = NSColor(red: 0.95, green: 0.27, blue: 0.23, alpha: 1).cgColor
        let level = shape(CGPath(roundedRect: c.rect(x + 2.2, 122.2, 3.6, 7.6), cornerWidth: 1 * s, cornerHeight: 1 * s, transform: nil),
                          fill: red, stroke: nil, c)
        // A small "!" over it, so it reads as a warning at the smallest size.
        let mark = shape(CGPath(roundedRect: c.rect(x + 8.3, 104, 2.4, 8.5), cornerWidth: 1.2 * s, cornerHeight: 1.2 * s, transform: nil),
                         fill: red, stroke: nil, c)
        let dot = shape(CGPath(ellipseIn: c.rect(x + 8.2, 114, 2.6, 2.6), transform: nil), fill: red, stroke: nil, c)
        for layer in [shell, nub, level, mark, dot] { prop.addSublayer(layer) }
        if animated {
            let blink = CABasicAnimation(keyPath: "opacity")
            blink.fromValue = 1
            blink.toValue = 0.15
            blink.duration = 0.7
            blink.autoreverses = true
            blink.repeatCount = .infinity
            blink.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            level.add(blink, forKey: "blink")
        }
        return prop
    }

    /// A Wi-Fi fan, struck through, its arcs lighting up in turn as if searching.
    private static func noSignal(_ c: Canvas, animated: Bool) -> CALayer {
        let x = groundX, base: CGFloat = 131, s = c.s
        let prop = container(c)
        let grey = NSColor(white: 0.45, alpha: 1).cgColor
        let center = c.point(x, base)
        let dot = shape(CGPath(ellipseIn: c.rect(x - 1.8, base - 1.8, 3.6, 3.6), transform: nil), fill: grey, stroke: nil, c)
        prop.addSublayer(dot)
        let start = now(prop)
        for (i, radius) in [6.0, 10.5, 15].enumerated() {
            let path = CGMutablePath()
            path.addArc(center: center, radius: radius * s, startAngle: .pi / 4, endAngle: 3 * .pi / 4, clockwise: false)
            let arc = shape(path, fill: nil, stroke: grey, width: 2.4, c)
            if animated {
                let glow = CAKeyframeAnimation(keyPath: "opacity")
                glow.values = [0.35, 1, 0.35, 0.35]
                glow.keyTimes = [0, 0.2, 0.45, 1]
                glow.duration = 1.8
                glow.repeatCount = .infinity
                glow.beginTime = start + Double(i) * 0.3
                glow.fillMode = .backwards
                arc.add(glow, forKey: "search")
            }
            prop.addSublayer(arc)
        }
        let slash = CGMutablePath()
        slash.move(to: c.point(x - 9, 113))
        slash.addLine(to: c.point(x + 9, 133))
        // A light edge keeps the slash readable over the arcs, on light and dark desktops.
        prop.addSublayer(shape(slash, fill: nil, stroke: NSColor(white: 1, alpha: 0.9).cgColor, width: 4.4, c))
        prop.addSublayer(shape(slash, fill: nil, stroke: NSColor(red: 0.95, green: 0.27, blue: 0.23, alpha: 1).cgColor, width: 2.4, c))
        return prop
    }

    /// A sweat drop beside the buddy's left eye, sliding down and fading, again and again.
    private static func sweat(_ c: Canvas, near eye: CGPoint, animated: Bool) -> CALayer {
        let s = c.s
        let prop = container(c)
        let x = eye.x - 18, y = eye.y - 16
        // A teardrop: pointed top, round bottom, 7 × 10 units.
        let path = CGMutablePath()
        path.move(to: c.point(x, y))
        path.addCurve(to: c.point(x - 3.5, y + 6.5), control1: c.point(x - 1, y + 2.5), control2: c.point(x - 3.5, y + 4))
        path.addArc(center: c.point(x, y + 6.5), radius: 3.5 * s, startAngle: .pi, endAngle: 0, clockwise: false)
        path.addCurve(to: c.point(x, y), control1: c.point(x + 3.5, y + 4), control2: c.point(x + 1, y + 2.5))
        path.closeSubpath()
        let drop = shape(path, fill: NSColor(red: 0.62, green: 0.85, blue: 0.98, alpha: 1).cgColor,
                         stroke: NSColor(red: 0.20, green: 0.50, blue: 0.78, alpha: 1).cgColor, width: 1.2, c)
        let shine = shape(CGPath(ellipseIn: c.rect(x - 2, y + 5, 1.6, 2.4), transform: nil),
                          fill: NSColor(white: 1, alpha: 0.9).cgColor, stroke: nil, c)
        drop.addSublayer(shine)
        if animated {
            let slide = CABasicAnimation(keyPath: "transform.translation.y")
            slide.fromValue = 0
            slide.toValue = -9 * s
            slide.timingFunction = CAMediaTimingFunction(name: .easeIn)
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.15, 0.7, 1]
            // Gone until the next drop, rather than back at rest.
            for anim in [slide, fade] {
                anim.duration = 1.6
                anim.fillMode = .forwards
            }
            let group = CAAnimationGroup()
            group.animations = [slide, fade]
            group.duration = 2.6
            group.repeatCount = .infinity
            drop.add(group, forKey: "sweat")
        }
        prop.addSublayer(drop)
        return prop
    }
}
