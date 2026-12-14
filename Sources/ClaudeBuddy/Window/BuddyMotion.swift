import QuartzCore

/// Whole-body motion (breathing, hops, the celebration jump, the bubble pulse) as Core Animation.
/// The render server plays these, so the app process stays idle; the same motion as SwiftUI
/// repeat-forever animations cost 5–15% CPU.
///
/// The layers belong to plain unflipped views, so y grows upwards and the bottom edge is minY.
@MainActor
enum BuddyMotion {
    static let celebrationDuration: CFTimeInterval = 1.0

    private static let keys = ["breathe", "bounce", "pulse", "peck"]

    static func apply(_ state: BuddyState, workingMotion: CharacterSpec.WorkingMotion = .breathe,
                      body: CALayer, shadow: CALayer, bubble: CALayer, scale s: CGFloat) {
        for layer in [body, shadow, bubble] {
            keys.forEach { layer.removeAnimation(forKey: $0) }
        }
        switch state {
        case .idle:
            breathe(body, duration: 3.2, amount: 0.035)
        case .working where workingMotion == .peck:
            peck(body)
        case .working:
            breathe(body, duration: 0.75, amount: 0.02)
        case .finished:
            bounce(body, shadow: shadow, heights: [16 * s, 9 * s], duration: celebrationDuration, repeats: false)
            breathe(body, duration: 2.4, amount: 0.025, delay: celebrationDuration)
        case .attention:
            bounce(body, shadow: shadow, heights: [7 * s], duration: 1.75, repeats: true)
            pulse(bubble)
        }
    }

    /// Gentle squash-and-stretch about the bottom centre, so Mochi stays planted on its shadow.
    private static func breathe(_ layer: CALayer, duration: CFTimeInterval, amount: CGFloat, delay: CFTimeInterval = 0) {
        let anim = CABasicAnimation(keyPath: "transform")
        anim.fromValue = CATransform3DIdentity
        anim.toValue = scaled(layer, about: bottomCenter(of: layer), x: 1 - amount * 0.4, y: 1 + amount)
        anim.duration = duration
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        if delay > 0 { anim.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + delay }
        layer.add(anim, forKey: "breathe")
    }

    /// Quick hops of the given heights (0.34 s each), then rest for the remainder of `duration`.
    /// The shadow shrinks while Mochi is in the air.
    private static func bounce(_ body: CALayer, shadow: CALayer, heights: [CGFloat], duration: CFTimeInterval, repeats: Bool) {
        let shadowCenter = CGPoint(x: shadow.bounds.midX, y: shadow.bounds.midY)
        var bodyValues = [CATransform3DIdentity]
        var shadowValues = [CATransform3DIdentity]
        var times: [NSNumber] = [0]
        var timing: [CAMediaTimingFunction] = []
        var t: CFTimeInterval = 0
        for h in heights {
            let squash = 1 - h / 45
            t += 0.15
            bodyValues.append(CATransform3DMakeTranslation(0, h, 0))
            shadowValues.append(scaled(shadow, about: shadowCenter, x: squash, y: squash))
            times.append(NSNumber(value: t / duration))
            timing.append(CAMediaTimingFunction(name: .easeOut))
            t += 0.19
            bodyValues.append(CATransform3DIdentity)
            shadowValues.append(CATransform3DIdentity)
            times.append(NSNumber(value: t / duration))
            timing.append(CAMediaTimingFunction(name: .easeIn))
        }
        bodyValues.append(CATransform3DIdentity)
        shadowValues.append(CATransform3DIdentity)
        times.append(1)
        timing.append(CAMediaTimingFunction(name: .linear))

        for (layer, values) in [(body, bodyValues), (shadow, shadowValues)] {
            let anim = CAKeyframeAnimation(keyPath: "transform")
            anim.values = values.map { NSValue(caTransform3D: $0) }
            anim.keyTimes = times
            anim.timingFunctions = timing
            anim.duration = duration
            anim.repeatCount = repeats ? .infinity : 1
            layer.add(anim, forKey: "bounce")
        }
    }

    /// Two quick forward pecks (towards the typing dots), then a pause.
    private static func peck(_ layer: CALayer) {
        let pivot = bottomCenter(of: layer)
        let down = rotated(layer, about: pivot, degrees: -9)
        let anim = CAKeyframeAnimation(keyPath: "transform")
        anim.values = [CATransform3DIdentity, down, CATransform3DIdentity, down, CATransform3DIdentity, CATransform3DIdentity]
            .map { NSValue(caTransform3D: $0) }
        anim.keyTimes = [0, 0.1, 0.22, 0.32, 0.44, 1]
        anim.duration = 1.4
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "peck")
    }

    private static func pulse(_ layer: CALayer) {
        let anim = CABasicAnimation(keyPath: "transform")
        anim.fromValue = CATransform3DIdentity
        anim.toValue = scaled(layer, about: bottomCenter(of: layer), x: 1.05, y: 1.05)
        anim.duration = 0.7
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(anim, forKey: "pulse")
    }

    private static func bottomCenter(of layer: CALayer) -> CGPoint {
        let b = layer.bounds
        return CGPoint(x: b.midX, y: b.minY)
    }

    /// A rotation about `pivot`; negative degrees turn clockwise on screen (y grows upwards).
    private static func rotated(_ layer: CALayer, about pivot: CGPoint, degrees: CGFloat) -> CATransform3D {
        let b = layer.bounds
        let dx = pivot.x - (b.minX + layer.anchorPoint.x * b.width)
        let dy = pivot.y - (b.minY + layer.anchorPoint.y * b.height)
        var t = CATransform3DMakeTranslation(-dx, -dy, 0)
        t = CATransform3DConcat(t, CATransform3DMakeRotation(degrees * .pi / 180, 0, 0, 1))
        return CATransform3DConcat(t, CATransform3DMakeTranslation(dx, dy, 0))
    }

    /// A scale about `pivot` (in the layer's bounds), whatever anchor point AppKit gave the layer.
    private static func scaled(_ layer: CALayer, about pivot: CGPoint, x: CGFloat, y: CGFloat) -> CATransform3D {
        let b = layer.bounds
        let dx = pivot.x - (b.minX + layer.anchorPoint.x * b.width)
        let dy = pivot.y - (b.minY + layer.anchorPoint.y * b.height)
        var t = CATransform3DMakeTranslation(-dx, -dy, 0)
        t = CATransform3DConcat(t, CATransform3DMakeScale(x, y, 1))
        return CATransform3DConcat(t, CATransform3DMakeTranslation(dx, dy, 0))
    }
}
