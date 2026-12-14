import AppKit
import QuartzCore
import SwiftUI

/// The small looping effects (sleepy "z", typing dots, waving arm, Bolt's antenna light, Puff's
/// rain cloud, Inky's bubbles, tentacles and ink, Swirl's flock) as Core Animation layers, for the same reason as `BuddyMotion`: SwiftUI
/// repeat-forever loops cost 4–11% CPU each.
///
/// Layers live in unflipped layer-hosting views, so y grows upwards. Positions are given on the
/// buddy's 160×140 canvas (y from the top) and converted here.
@MainActor
enum BuddyEffects {
    /// `back` sits behind the buddy (arms emerge from behind the body); `front` sits on top.
    static func apply(_ state: BuddyState, isError: Bool, character: BuddyCharacter,
                      back: CALayer, front: CALayer, scale s: CGFloat, contentsScale: CGFloat) {
        back.sublayers = nil
        front.sublayers = nil
        let canvas = Canvas(s: s)
        let spec = character.spec
        if character == .swirl { back.addSublayer(swirlFlock(canvas, state: state, isError: isError)) }
        switch state {
        case .idle:
            front.addSublayer(character == .inky ? bubbles(canvas, at: spec.zAnchor) : sleepyZ(canvas, at: spec.zAnchor))
        case .working:
            if character == .inky { back.addSublayer(ripplingTentacles(canvas)) }
            front.addSublayer(typingDots(canvas, at: spec.dotsAnchor))
        case .attention:
            // The glow goes first so the waving arm sits on top of it, not under a red tint.
            back.addSublayer(attentionGlow(canvas))
            if character == .prickle, let arm = spec.arm {
                back.addSublayer(cactusArm(canvas, arm))
            } else if let arm = spec.arm {
                (arm.wavesInFront ? front : back).addSublayer(wavingArm(canvas, arm))
            }
            if character == .puff && isError { front.addSublayer(rainCloud(canvas)) }
            if character == .inky && isError { front.addSublayer(inkPuff(canvas)) }
        case .finished:
            break
        }
        if let light = spec.statusLight { front.addSublayer(statusLight(canvas, light, state: state)) }
        for layer in (back.sublayers ?? []) + (front.sublayers ?? []) { setContentsScale(layer, contentsScale) }
    }

    private struct Canvas {
        let s: CGFloat
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: (140 - y) * s) }
        func point(_ p: CGPoint) -> CGPoint { point(p.x, p.y) }
    }

    private static func setContentsScale(_ layer: CALayer, _ scale: CGFloat) {
        layer.contentsScale = scale
        layer.sublayers?.forEach { setContentsScale($0, scale) }
    }

    private static func cg(_ color: Color) -> CGColor { NSColor(color).cgColor }

    private static func now(_ layer: CALayer) -> CFTimeInterval { layer.convertTime(CACurrentMediaTime(), from: nil) }

    private static func circle(diameter: CGFloat, color: CGColor) -> CALayer {
        let layer = CALayer()
        layer.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
        layer.cornerRadius = diameter / 2
        layer.backgroundColor = color
        return layer
    }

    /// A "z" drifts up and fades every 6 s.
    private static func sleepyZ(_ c: Canvas, at anchor: CGPoint) -> CALayer {
        let z = CATextLayer()
        let base = NSFont.systemFont(ofSize: 14 * c.s, weight: .heavy)
        z.font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: 14 * c.s)
        z.fontSize = 14 * c.s
        z.string = "z"
        z.alignmentMode = .center
        z.foregroundColor = cg(MochiPalette.outline)
        z.bounds = CGRect(x: 0, y: 0, width: 16 * c.s, height: 20 * c.s)
        z.position = c.point(anchor)
        z.opacity = 0

        let drift = CABasicAnimation(keyPath: "position")
        drift.fromValue = c.point(anchor)
        drift.toValue = c.point(anchor.x + 14, anchor.y - 26)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.6
        grow.toValue = 1.25
        for anim in [drift, fade, grow] {
            anim.duration = 2.6
            anim.timingFunction = CAMediaTimingFunction(name: .easeOut)
        }
        let group = CAAnimationGroup()
        group.animations = [drift, fade, grow]
        group.duration = 6
        group.repeatCount = .infinity
        group.beginTime = now(z) + 0.8
        z.add(group, forKey: "z")
        return z
    }

    /// White pill with three dots bouncing in sequence.
    private static func typingDots(_ c: Canvas, at anchor: CGPoint) -> CALayer {
        let s = c.s
        let dot: CGFloat = 5 * s, gap: CGFloat = 3 * s, padX: CGFloat = 7 * s, padY: CGFloat = 6 * s
        let pill = CALayer()
        pill.bounds = CGRect(x: 0, y: 0, width: 3 * dot + 2 * gap + 2 * padX, height: dot + 2 * padY)
        pill.position = c.point(anchor)
        pill.backgroundColor = .white
        pill.cornerRadius = pill.bounds.height / 2
        pill.shadowColor = .black
        pill.shadowOpacity = 0.15
        pill.shadowRadius = 2 * s
        pill.shadowOffset = CGSize(width: 0, height: -s)

        let start = now(pill)
        for i in 0..<3 {
            let d = circle(diameter: dot, color: cg(MochiPalette.ink.opacity(0.65)))
            d.position = CGPoint(x: padX + dot / 2 + CGFloat(i) * (dot + gap), y: pill.bounds.midY)
            let bob = CABasicAnimation(keyPath: "transform.translation.y")
            bob.fromValue = -2 * s
            bob.toValue = 2.5 * s
            bob.duration = 0.4
            bob.autoreverses = true
            bob.repeatCount = .infinity
            bob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            bob.beginTime = start + Double(i) * 0.13
            bob.fillMode = .backwards
            d.add(bob, forKey: "bob")
            pill.addSublayer(d)
        }
        return pill
    }

    /// The right arm (or wing), raised and waving from the shoulder.
    private static func wavingArm(_ c: Canvas, _ spec: ArmSpec) -> CALayer {
        let s = c.s
        let arm = CAShapeLayer()
        let size = CGSize(width: spec.size.width * s, height: spec.size.height * s)
        let radius = min(size.width, size.height) / 2
        arm.bounds = CGRect(origin: .zero, size: size)
        arm.path = CGPath(roundedRect: arm.bounds, cornerWidth: radius, cornerHeight: radius, transform: nil)
        arm.fillColor = cg(spec.fill)
        arm.strokeColor = cg(spec.stroke)
        arm.lineWidth = 1.2 * s
        arm.anchorPoint = CGPoint(x: 0.5, y: 0)   // the shoulder
        armEnd(on: arm, spec, s: s)
        arm.position = c.point(spec.rightShoulder)
        arm.transform = CATransform3DMakeRotation(-spec.waveFrom * .pi / 180, 0, 0, 1)

        // Positive z-rotation is counter-clockwise here; the right arm tilts outwards (clockwise).
        let wave = CABasicAnimation(keyPath: "transform.rotation.z")
        wave.fromValue = -spec.waveFrom * Double.pi / 180
        wave.toValue = -spec.waveTo * Double.pi / 180
        wave.duration = spec.waveDuration
        wave.autoreverses = true
        wave.repeatCount = .infinity
        wave.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        arm.add(wave, forKey: "wave")
        return arm
    }

    /// The cuff and hand (or claw) at the end of a waving arm. The arm layer's y grows upwards from
    /// the shoulder, so the end of the arm is at the top of its bounds.
    private static func armEnd(on arm: CAShapeLayer, _ spec: ArmSpec, s: CGFloat) {
        let w = arm.bounds.width, h = arm.bounds.height
        if let cuff = spec.cuff, let armPath = arm.path {
            // Matches the cuff band BuddyView bodies draw on raised sleeves.
            let band = CAShapeLayer()
            band.path = CGPath(rect: CGRect(x: 0, y: h - 8.1 * s, width: w, height: 3.5 * s), transform: nil)
                .intersection(armPath)
            band.fillColor = cg(cuff)
            arm.addSublayer(band)
        }
        switch spec.hand {
        case .none:
            break
        case .round(let fill, let stroke):
            let hand = circle(diameter: 10 * s, color: cg(fill))
            hand.borderColor = cg(stroke)
            hand.borderWidth = 1 * s
            hand.position = CGPoint(x: w / 2, y: h + 2 * s)
            arm.addSublayer(hand)
        case .claw(let fill, let stroke):
            // A pincer claw, with the wrist at the arm's end.
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w / 2 + (x - 7) * s, y: h + (y - 1.5) * s) }
            let pincers = CAShapeLayer()
            let path = CGMutablePath()
            path.move(to: p(4.5, 4))
            path.addQuadCurve(to: p(4, 11), control: p(0.5, 7))
            path.move(to: p(9.5, 4))
            path.addQuadCurve(to: p(10, 11), control: p(13.5, 7))
            pincers.path = path
            pincers.fillColor = nil
            pincers.strokeColor = cg(stroke)
            pincers.lineWidth = 2.8 * s
            pincers.lineCap = .round
            let wrist = CAShapeLayer()
            let rect = CGRect(x: w / 2 - 4 * s, y: h - 1 * s, width: 8 * s, height: 5 * s)
            wrist.path = CGPath(roundedRect: rect, cornerWidth: 1.5 * s, cornerHeight: 1.5 * s, transform: nil)
            wrist.fillColor = cg(fill)
            wrist.strokeColor = cg(stroke)
            wrist.lineWidth = 1 * s
            arm.addSublayer(pincers)
            arm.addSublayer(wrist)
        }
    }

    /// Soft red radial glow behind the buddy (the live version of BuddyView's snapshot glow).
    private static func attentionGlow(_ c: Canvas) -> CALayer {
        let glow = CAGradientLayer()
        glow.type = .radial
        glow.bounds = CGRect(x: 0, y: 0, width: 160 * c.s, height: 130 * c.s)
        glow.position = c.point(80, 84)
        let red = NSColor(MochiPalette.alert)
        glow.colors = [red.withAlphaComponent(0.4).cgColor, red.withAlphaComponent(0.4).cgColor, red.withAlphaComponent(0).cgColor]
        glow.locations = [0, 0.25, 0.94]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        return glow
    }

    /// Prickle's whole right arm (the same L shape SwiftUI draws), rocking from where it leaves the trunk.
    private static func cactusArm(_ c: Canvas, _ spec: ArmSpec) -> CALayer {
        let s = c.s
        let pivot = CactusArm.pivot(right: true)
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 160 * s, height: 140 * s)
        container.anchorPoint = CGPoint(x: pivot.x / 160, y: (140 - pivot.y) / 140)
        container.position = c.point(pivot)
        let path = CactusArm.path(right: true) { c.point($0) }
        for (width, color) in [(CactusArm.thickness + 2.4, cg(PricklePalette.outline.opacity(0.5))),
                               (CactusArm.thickness, cg(PricklePalette.arm))] {
            let stroke = CAShapeLayer()
            stroke.frame = container.bounds
            stroke.path = path
            stroke.fillColor = nil
            stroke.strokeColor = color
            stroke.lineWidth = width * s
            stroke.lineCap = .round
            stroke.lineJoin = .round
            container.addSublayer(stroke)
        }
        let wave = CABasicAnimation(keyPath: "transform.rotation.z")
        wave.fromValue = -spec.waveFrom * Double.pi / 180
        wave.toValue = -spec.waveTo * Double.pi / 180
        wave.duration = spec.waveDuration
        wave.autoreverses = true
        wave.repeatCount = .infinity
        wave.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        container.add(wave, forKey: "wave")
        return container
    }

    /// Bolt's antenna bulb: dim when idle, blinking blue while working, steady
    /// green when done, flashing red when it needs you.
    private static func statusLight(_ c: Canvas, _ spec: CharacterSpec.StatusLight, state: BuddyState) -> CALayer {
        let color = cg(BoltPalette.light(state))
        let light = circle(diameter: spec.diameter * c.s, color: color)
        light.position = c.point(spec.center)
        light.shadowColor = color
        light.shadowRadius = state == .idle ? 0 : spec.diameter * 0.55 * c.s
        light.shadowOpacity = state == .idle ? 0 : 0.9
        light.shadowOffset = .zero
        light.opacity = state == .idle ? 0.6 : 1

        let blinkDuration: CFTimeInterval? = switch state {
        case .working: 0.5
        case .attention: 0.25
        default: nil
        }
        if let blinkDuration {
            let blink = CABasicAnimation(keyPath: "opacity")
            blink.fromValue = 1
            blink.toValue = 0.2
            blink.duration = blinkDuration
            blink.autoreverses = true
            blink.repeatCount = .infinity
            light.add(blink, forKey: "blink")
        }
        return light
    }

    /// A small grey cloud by Puff's head, raining.
    private static func rainCloud(_ c: Canvas) -> CALayer {
        let s = c.s
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 40 * s, height: 44 * s)
        container.position = c.point(42, 40)   // upper left, clear of the badge
        let start = now(container)

        // Drops first, so the cloud covers where they start.
        for (i, x) in [12.0, 20, 28].enumerated() {
            let drop = CALayer()
            drop.bounds = CGRect(x: 0, y: 0, width: 2.2 * s, height: 6 * s)
            drop.cornerRadius = 1.1 * s
            drop.backgroundColor = cg(PuffPalette.rain)
            drop.opacity = 0
            let fall = CABasicAnimation(keyPath: "position")
            fall.fromValue = CGPoint(x: x * s, y: 30 * s)
            fall.toValue = CGPoint(x: x * s, y: 6 * s)
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.15, 0.7, 1]
            let group = CAAnimationGroup()
            group.animations = [fall, fade]
            group.duration = 0.7
            group.repeatCount = .infinity
            group.beginTime = start + Double(i) * 0.23
            drop.add(group, forKey: "rain")
            container.addSublayer(drop)
        }
        for (x, y, r) in [(13.0, 34.0, 8.0), (21, 38, 10), (29, 34, 7)] {
            let puff = circle(diameter: 2 * r * s, color: cg(PuffPalette.storm))
            puff.position = CGPoint(x: x * s, y: y * s)
            container.addSublayer(puff)
        }
        return container
    }

    /// Inky's dozing bubbles: three rise from by its head, wobbling, and pop, every 4.5 s.
    private static func bubbles(_ c: Canvas, at anchor: CGPoint) -> CALayer {
        let s = c.s
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 160 * s, height: 140 * s)
        container.position = c.point(80, 70)
        let start = now(container)
        for (i, d) in [7.0, 5, 4].enumerated() {
            let bubble = circle(diameter: d * s, color: cg(InkyPalette.bubble.opacity(0.5)))
            bubble.borderColor = cg(InkyPalette.outline.opacity(0.7))
            bubble.borderWidth = 1 * s
            bubble.opacity = 0
            let rise = CAKeyframeAnimation(keyPath: "position")
            rise.values = [c.point(anchor), c.point(anchor.x + 5, anchor.y - 12),
                           c.point(anchor.x - 2, anchor.y - 22), c.point(anchor.x + 4, anchor.y - 32)].map { NSValue(point: $0) }
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.15, 0.8, 1]
            for anim in [rise, fade] { anim.duration = 2.4 }
            let group = CAAnimationGroup()
            group.animations = [rise, fade]
            group.duration = 4.5
            group.repeatCount = .infinity
            group.beginTime = start + 0.6 + Double(i) * 0.45
            bubble.add(group, forKey: "bubble")
            container.addSublayer(bubble)
        }
        return container
    }

    /// All of Inky's tentacles (the same shapes SwiftUI draws), swaying one after another like typing.
    private static func ripplingTentacles(_ c: Canvas) -> CALayer {
        let s = c.s
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 160 * s, height: 140 * s)
        container.position = c.point(80, 70)
        let start = now(container)
        for i in 0..<InkyTentacle.count {
            let from = InkyTentacle.path(i, wiggle: -4) { c.point($0) }
            let to = InkyTentacle.path(i, wiggle: 4) { c.point($0) }
            for (width, color) in [(InkyTentacle.thickness + 2.4, cg(InkyPalette.outline.opacity(0.5))),
                                   (InkyTentacle.thickness, cg(InkyPalette.tentacle))] {
                let stroke = CAShapeLayer()
                stroke.frame = container.bounds
                stroke.path = from
                stroke.fillColor = nil
                stroke.strokeColor = color
                stroke.lineWidth = width * s
                stroke.lineCap = .round
                stroke.lineJoin = .round
                let sway = CABasicAnimation(keyPath: "path")
                sway.fromValue = from
                sway.toValue = to
                sway.duration = 0.35
                sway.autoreverses = true
                sway.repeatCount = .infinity
                sway.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                sway.beginTime = start + Double(i) * 0.09
                sway.fillMode = .backwards
                stroke.add(sway, forKey: "sway")
                container.addSublayer(stroke)
            }
        }
        return container
    }

    /// Swirl's flock (the dots SwiftUI draws in snapshots), flying its figure-eight: turning slowly while
    /// working and done, gathering into a ring when done, beating like a heart when it needs you, and
    /// jittering and dropping every third dot on errors.
    private static func swirlFlock(_ c: Canvas, state: BuddyState, isError: Bool) -> CALayer {
        typealias F = SwirlFlock
        let s = c.s
        let flight = F.Flight(state, isError: isError)
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 160 * s, height: 140 * s)
        // Turn and pulse about the flock's centre, not the canvas's.
        container.anchorPoint = CGPoint(x: F.center.x / 160, y: (140 - F.center.y) / 140)
        container.position = c.point(F.center)

        if let turn = flight.turn {
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = 0
            spin.toValue = -2 * CGFloat.pi
            spin.duration = turn
            spin.repeatCount = .infinity
            container.add(spin, forKey: "turn")
        }
        if state == .attention && !isError {
            let beat = CAKeyframeAnimation(keyPath: "transform.scale")
            beat.values = F.heartbeat.scales
            beat.keyTimes = F.heartbeat.keyTimes.map { NSNumber(value: $0) }
            beat.duration = F.heartbeat.duration
            beat.repeatCount = .infinity
            beat.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            container.add(beat, forKey: "heartbeat")
        }

        let samples = 96
        for dot in F.dots {
            let (rgb, opacity) = F.color(dot, state, isError: isError)
            let layer = circle(diameter: dot.diameter * s, color: rgb.cgColor(opacity))
            let route = (0...samples).map { k in
                c.point(F.point(dot, s: CGFloat(k) / CGFloat(samples) * 2 * .pi, flight))
            }
            layer.position = route[0]
            let fly = CAKeyframeAnimation(keyPath: "position")
            fly.values = route.map { NSValue(point: $0) }
            fly.calculationMode = .cubic
            fly.duration = flight.period
            fly.repeatCount = .infinity
            layer.add(fly, forKey: "fly")

            if state == .finished {
                // Added on top of the flight: the pull from where the dot is towards its place on the
                // ring, once round the route (so the two stay in step).
                let steps = 40
                var values: [NSValue] = [], times: [NSNumber] = []
                for k in 0...steps {
                    let t = F.ringDuration * CGFloat(k) / CGFloat(steps)
                    let from = F.point(dot, s: t * flight.speed, flight), to = F.ringPoint(dot, t: t)
                    let w = F.ringWeight(t: t)
                    values.append(NSValue(point: CGPoint(x: (to.x - from.x) * w * s, y: -(to.y - from.y) * w * s)))
                    times.append(NSNumber(value: Double(t) / flight.period))
                }
                values.append(NSValue(point: .zero))
                times.append(1)
                let ring = CAKeyframeAnimation(keyPath: "position")
                ring.values = values
                ring.keyTimes = times
                ring.isAdditive = true
                ring.duration = flight.period
                ring.repeatCount = .infinity
                layer.add(ring, forKey: "ring")
            }

            if state == .attention && isError {
                let jitter = CAKeyframeAnimation(keyPath: "position")
                jitter.values = (0..<6).map { k in
                    let a = Double(dot.index * 7 + k * 13)
                    return NSValue(point: CGPoint(x: sin(a * 1.7) * 1.2 * s, y: cos(a * 2.3) * 1.2 * s))
                }
                jitter.calculationMode = .discrete
                jitter.isAdditive = true
                jitter.duration = 0.35
                jitter.repeatCount = .infinity
                layer.add(jitter, forKey: "jitter")

                if dot.falls {
                    let drop = CABasicAnimation(keyPath: "transform.translation.y")
                    drop.fromValue = 0
                    drop.toValue = -46 * s
                    drop.timingFunction = CAMediaTimingFunction(name: .easeIn)
                    let fade = CABasicAnimation(keyPath: "opacity")
                    fade.fromValue = 1
                    fade.toValue = 0
                    let group = CAAnimationGroup()
                    group.animations = [drop, fade]
                    group.duration = 1.8
                    group.repeatCount = .infinity
                    group.timeOffset = dot.fall * 1.8
                    layer.add(group, forKey: "fall")
                }
            }
            container.addSublayer(layer)
        }
        return container
    }

    /// A dark ink cloud by Inky's tentacles that puffs out and fades, every 2 s.
    private static func inkPuff(_ c: Canvas) -> CALayer {
        let s = c.s
        let container = CALayer()
        container.bounds = CGRect(x: 0, y: 0, width: 40 * s, height: 40 * s)
        container.position = c.point(30, 116)
        let start = now(container)
        for (i, (x, y, r)) in [(13.0, 18.0, 8.0), (22, 24, 10), (29, 16, 7), (18, 12, 6)].enumerated() {
            let puff = circle(diameter: 2 * r * s, color: cg(InkyPalette.inkCloud))
            puff.position = CGPoint(x: x * s, y: y * s)
            puff.opacity = 0
            let grow = CABasicAnimation(keyPath: "transform.scale")
            grow.fromValue = 0.3
            grow.toValue = 1.2
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 0.85, 0.6, 0]
            fade.keyTimes = [0, 0.15, 0.6, 1]
            for anim in [grow, fade] {
                anim.duration = 1.4
                anim.timingFunction = CAMediaTimingFunction(name: .easeOut)
            }
            let group = CAAnimationGroup()
            group.animations = [grow, fade]
            group.duration = 2
            group.repeatCount = .infinity
            group.beginTime = start + Double(i) * 0.06
            puff.add(group, forKey: "ink")
            container.addSublayer(puff)
        }
        return container
    }
}

/// A layer-hosting view (we own its layer tree) that never takes clicks.
final class EffectLayerView: NSView {
    init() {
        super.init(frame: .zero)
        layer = CALayer()
        wantsLayer = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
