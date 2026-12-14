import SwiftUI

enum SwirlPalette {
    static let ink = Color(red: 0.11, green: 0.13, blue: 0.32)
    /// The clear core behind the face, so the eyes read over the dots.
    static let core = Color.white
    static let dark = SwirlFlock.RGB(r: 0.20, g: 0.27, b: 0.62)
    static let light = SwirlFlock.RGB(r: 0.45, g: 0.54, b: 0.92)
    static let gold = SwirlFlock.RGB(r: 0.95, g: 0.70, b: 0.20)
    static let orange = SwirlFlock.RGB(r: 1.0, g: 0.50, b: 0.22)
    static let red = SwirlFlock.RGB(r: 0.89, g: 0.25, b: 0.25)
}

extension CharacterSpec {
    static let swirl = CharacterSpec(
        name: "Swirl", body: SwirlBody.self, icon: BuddyIcons.drawSwirl,
        leftEye: CGPoint(x: 67, y: 74), rightEye: CGPoint(x: 93, y: 74), eyeSize: CGSize(width: 10, height: 13),
        ink: SwirlPalette.ink,
        mouth: CGPoint(x: 80, y: 88), mouthScale: 0.75,
        zAnchor: CGPoint(x: 124, y: 30), dotsAnchor: CGPoint(x: 140, y: 34), badgeAnchor: CGPoint(x: 124, y: 36))
}

/// Swirl's flock: dots inside an invisible circle, each following the same figure-eight a little
/// behind the one before, like starlings. Canvas units (y down). Shared by the SwiftUI snapshot pose
/// and the live Core Animation flock (`BuddyEffects.swirlFlock`), so the two always match.
enum SwirlFlock {
    static let center = CGPoint(x: 80, y: 78)
    static let radius: CGFloat = 54
    static let count = 76

    struct RGB {
        var r, g, b: Double
        func mixed(_ other: RGB, _ amount: Double) -> RGB {
            RGB(r: r + (other.r - r) * amount, g: g + (other.g - g) * amount, b: b + (other.b - b) * amount)
        }
        func color(_ opacity: Double) -> Color { Color(red: r, green: g, blue: b).opacity(opacity) }
        func cgColor(_ opacity: Double) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: opacity) }
    }

    struct Dot {
        let index: Int
        /// How far behind the leader it flies, in radians along the route.
        let lag: CGFloat
        /// Its place in the flock, -1...1 on each axis, scaled by the flight's spread.
        let offset: CGVector
        let diameter: CGFloat
        let light: Bool
        /// Its place on the ring it forms when done.
        let ringAngle: CGFloat
        /// Where in its fall it starts on errors, 0...1.
        let fall: Double
        /// Every third dot drops out of the circle on errors.
        var falls: Bool { index % 3 == 0 }
    }

    static let dots: [Dot] = {
        var seed: UInt64 = 0x5EED
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(seed >> 33) / CGFloat(1 << 31)
        }
        return (0..<count).map { i in
            let diameter = 2.6 + random() * 3.2
            return Dot(index: i, lag: CGFloat(i) * 0.04,
                       offset: CGVector(dx: random() * 2 - 1, dy: random() * 2 - 1),
                       diameter: diameter, light: diameter < 4.4,
                       ringAngle: CGFloat(i) / CGFloat(count) * 2 * .pi, fall: Double(random()))
        }
    }()

    /// How the flock flies in a state: the figure-eight's size and height, how loosely the dots
    /// keep together, and how fast they go round (radians a second; once round is 2π).
    struct Flight {
        var speed: CGFloat
        var width: CGFloat
        var height: CGFloat
        /// Moves the route down (dozing dots settle in the bottom of the circle).
        var drop: CGFloat = 0
        var spreadX: CGFloat
        var spreadY: CGFloat
        /// Seconds for the whole flock to turn once about the centre; nil keeps it still.
        var turn: CFTimeInterval?

        init(_ state: BuddyState, isError: Bool) {
            switch state {
            case .idle:
                self.init(speed: 0.3, width: 0.5, height: 0.12, drop: 0.35, spreadX: 0.3, spreadY: 0.15)
            case .working:
                self.init(speed: 1.5, width: 0.64, height: 0.44, spreadX: 0.2, spreadY: 0.2, turn: 14)
            case .finished:
                self.init(speed: 0.8, width: 0.46, height: 0.26, spreadX: 0.34, spreadY: 0.34, turn: 24)
            case .attention:
                self = isError
                    ? Flight(speed: 1.1, width: 0.46, height: 0.26, spreadX: 0.36, spreadY: 0.36)
                    : Flight(speed: 0.7, width: 0.46, height: 0.26, spreadX: 0.34, spreadY: 0.34)
            }
        }

        private init(speed: CGFloat, width: CGFloat, height: CGFloat, drop: CGFloat = 0,
                     spreadX: CGFloat, spreadY: CGFloat, turn: CFTimeInterval? = nil) {
            self.speed = speed
            self.width = width
            self.height = height
            self.drop = drop
            self.spreadX = spreadX
            self.spreadY = spreadY
            self.turn = turn
        }

        var period: CFTimeInterval { 2 * .pi / Double(speed) }
    }

    /// Where `dot` is when the leader is `s` radians along the route, kept inside the circle.
    static func point(_ dot: Dot, s: CGFloat, _ flight: Flight) -> CGPoint {
        let a = s - dot.lag
        let x = sin(a) * flight.width + dot.offset.dx * flight.spreadX
        let y = flight.drop + sin(2 * a) * flight.height + dot.offset.dy * flight.spreadY
        return inside(CGPoint(x: center.x + x * radius, y: center.y + y * radius), dot)
    }

    /// Where `dot` sits on the ring it forms when done, `t` seconds in (the ring turns slowly).
    static func ringPoint(_ dot: Dot, t: CGFloat) -> CGPoint {
        let a = dot.ringAngle + 0.8 * t, r = radius - 5
        return CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
    }

    /// How far the dots have gathered into the ring, `t` seconds into a celebration: in fast, a
    /// moment held, then back to the flock.
    static func ringWeight(t: CGFloat) -> CGFloat {
        if t < 0.6 { return 1 - pow(1 - t / 0.6, 3) }
        if t < 1.8 { return 1 }
        return max(0, 1 - (t - 1.8) / 0.9)
    }
    static let ringDuration: CGFloat = 2.7

    private static func inside(_ p: CGPoint, _ dot: Dot) -> CGPoint {
        let dx = p.x - center.x, dy = p.y - center.y, d = hypot(dx, dy)
        let limit = radius - dot.diameter / 2
        guard d > limit else { return p }
        return CGPoint(x: center.x + dx / d * limit, y: center.y + dy / d * limit)
    }

    /// Indigo dots, gold when done, orange when it needs you, red on errors; dimmer while dozing.
    static func color(_ dot: Dot, _ state: BuddyState, isError: Bool) -> (RGB, Double) {
        let base = dot.light ? SwirlPalette.light : SwirlPalette.dark
        switch state {
        case .idle: return (base, 0.6)
        case .working: return (base, 0.9)
        case .finished: return (base.mixed(SwirlPalette.gold, 0.8), 0.9)
        case .attention: return (base.mixed(isError ? SwirlPalette.red : SwirlPalette.orange, 0.8), 0.9)
        }
    }

    /// The heartbeat that pulses the flock while it needs you: two beats, then a rest.
    static let heartbeat: (scales: [CGFloat], keyTimes: [Double], duration: CFTimeInterval) =
        ([1, 1.1, 1, 1.06, 1, 1], [0, 0.07, 0.15, 0.25, 0.35, 1], 1.1)
}

/// Swirl: a flock of dots swirling inside an invisible circle. Settles to the bottom while dozing,
/// streams fast round its face while working, gathers into a ring when done, beats like a heart
/// when it needs you, and jitters and drops dots on errors.
struct SwirlBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.swirl
    private typealias F = SwirlFlock

    var body: some View {
        let s = pose.s
        ZStack {
            // Live, BuddyEffects flies the flock.
            if !pose.animated {
                ForEach(F.dots, id: \.index) { dot in
                    let (rgb, opacity) = F.color(dot, pose.state, isError: pose.isError)
                    let (p, fade) = restingPoint(dot)
                    Circle().fill(rgb.color(opacity * fade)).unit(p.x, p.y, dot.diameter, dot.diameter, s)
                }
            }
            Circle()
                .fill(RadialGradient(colors: [SwirlPalette.core.opacity(0.85), SwirlPalette.core.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: 30 * s))
                .unit(F.center.x, F.center.y, 60, 60, s)

            BuddyFace(spec: spec, pose: pose)
        }
        .frame(width: 160 * s, height: 140 * s)
    }

    /// The snapshot pose: the flock part-way round, the full ring when done, pulsed when it needs
    /// you, and with its falling dots part-way down on errors.
    private func restingPoint(_ dot: F.Dot) -> (CGPoint, Double) {
        let flight = F.Flight(pose.state, isError: pose.isError)
        switch pose.state {
        case .finished:
            return (F.ringPoint(dot, t: 1.2), 1)
        case .attention where pose.isError && dot.falls:
            let p = F.point(dot, s: 1.2, flight), f = dot.fall
            return (CGPoint(x: p.x, y: p.y + f * f * 46), 1 - f)
        case .attention:
            let p = F.point(dot, s: 1.2, flight), k: CGFloat = 1.06
            return (CGPoint(x: F.center.x + (p.x - F.center.x) * k, y: F.center.y + (p.y - F.center.y) * k), 1)
        default:
            return (F.point(dot, s: 1.2, flight), 1)
        }
    }
}

extension BuddyIcons {
    /// A round core with its eyes punched out, circled by a trail of dots that grow as they go round.
    static func drawSwirl(_ cg: CGContext) {
        cg.fillEllipse(in: CGRect(x: 4.6, y: 5.4, width: 8.8, height: 8))
        for i in 0..<11 {
            let a = -CGFloat.pi / 2 + CGFloat(i) * 0.5, d = 0.6 + CGFloat(i) * 0.2
            let c = CGPoint(x: 9 + cos(a) * 7.2, y: 9.4 + sin(a) * 7.2)
            cg.fillEllipse(in: CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d))
        }
        eyes(cg, y: 8, left: 6.5, right: 9.8, size: CGSize(width: 1.6, height: 2.2))
    }
}
