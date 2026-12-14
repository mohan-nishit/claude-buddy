import SwiftUI

enum InkyPalette {
    static let top = Color(red: 0.58, green: 0.88, blue: 0.86)
    static let bottom = Color(red: 0.31, green: 0.71, blue: 0.73)
    static let outline = Color(red: 0.17, green: 0.47, blue: 0.51)
    /// The head's gradient colour where the tentacles leave it, so they read as one body.
    static let tentacle = Color(red: 0.34, green: 0.73, blue: 0.75)
    static let spot = Color(red: 0.24, green: 0.60, blue: 0.63)
    static let ink = Color(red: 0.12, green: 0.22, blue: 0.28)
    static let cheek = Color(red: 1.0, green: 0.55, blue: 0.50)
    static let bubble = Color(red: 0.86, green: 0.97, blue: 1.0)
    static let inkCloud = Color(red: 0.16, green: 0.18, blue: 0.30)
}

/// Inky's tentacles: down from under the head, then a tip that curls outwards. Canvas units (y down).
/// Shared by the SwiftUI drawing and the Core Animation ripple, so the two always match.
enum InkyTentacle {
    static let thickness: CGFloat = 12
    static let count = 5
    private static let bases: [CGFloat] = [44, 62, 80, 98, 116]
    private static let directions: [CGFloat] = [-1, -1, 0.5, 1, 1]

    /// `wiggle` sways the middle sideways (the working ripple); `curl` lifts the tip
    /// (negative flops it flat while dozing, 1 when happy).
    static func path(_ i: Int, wiggle: CGFloat = 0, curl: CGFloat = 0, map: (CGPoint) -> CGPoint) -> CGPath {
        let x = bases[i], d = directions[i]
        let path = CGMutablePath()
        path.move(to: map(CGPoint(x: x, y: 100)))
        path.addQuadCurve(to: map(CGPoint(x: x + d * 7, y: 124)), control: map(CGPoint(x: x + d * 2 + wiggle, y: 118)))
        path.addQuadCurve(to: map(CGPoint(x: x + d * (16 + 2 * curl), y: 122 - 8 * curl)),
                          control: map(CGPoint(x: x + d * 13, y: 130)))
        return path
    }

    static func curl(_ state: BuddyState) -> CGFloat {
        switch state {
        case .idle: -0.4
        case .working: 0
        case .finished: 1
        case .attention: 0.5
        }
    }
}

struct InkyTentacleShape: Shape {
    let index: Int
    var curl: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let s = rect.width / 160
        return Path(InkyTentacle.path(index, curl: curl) { CGPoint(x: rect.minX + $0.x * s, y: rect.minY + $0.y * s) })
    }
}

/// Inky: a baby octopus. Blows bubbles while dozing, ripples its tentacles while working,
/// curls them up when done, and puffs a little ink cloud on errors.
struct InkyBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.inky
    private typealias P = InkyPalette

    var body: some View {
        let s = pose.s
        ZStack {
            // Live, BuddyEffects ripples all the tentacles while working.
            if !(pose.state == .working && pose.animated) {
                ForEach(0..<InkyTentacle.count, id: \.self) { i in
                    if tentacleAtRest(i) { tentacle(i) }
                }
            }

            Ellipse()
                .fill(LinearGradient(colors: [P.top, P.bottom], startPoint: .top, endPoint: .bottom))
                .overlay(Ellipse().stroke(P.outline.opacity(0.5), lineWidth: 1.2 * s))
                .unit(80, 70, 100, 84, s)
            ForEach(Self.spots.indices, id: \.self) { i in
                let (x, y, d) = Self.spots[i]
                Circle().fill(P.spot.opacity(0.45)).unit(x, y, d, d, s)
            }
            Ellipse()
                .fill(RadialGradient(colors: [.white.opacity(0.75), .white.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: 14 * s))
                .unit(58, 46, 28, 15, s, rotation: -30)

            BuddyFace(spec: spec, pose: pose)

            if pose.state == .attention && pose.isError && !pose.animated {
                // Live, BuddyEffects puffs this ink cloud.
                InkCloud(s: s).position(x: 30 * s, y: 116 * s)
            }
        }
        .frame(width: 160 * s, height: 140 * s)
    }

    private static let spots: [(CGFloat, CGFloat, CGFloat)] = [(102, 42, 9), (114, 56, 6), (90, 34, 5)]

    /// The outer tentacles double as arms: they lift to celebrate, and the right one waves.
    private func tentacleAtRest(_ i: Int) -> Bool {
        switch i {
        case 0: pose.arm(left: true, spec: spec) == .rest
        case InkyTentacle.count - 1: pose.arm(left: false, spec: spec) == .rest
        default: true
        }
    }

    private func tentacle(_ i: Int) -> some View {
        let s = pose.s
        let curl = InkyTentacle.curl(pose.state)
        return ZStack {
            InkyTentacleShape(index: i, curl: curl)
                .stroke(P.outline.opacity(0.5), style: StrokeStyle(lineWidth: (InkyTentacle.thickness + 2.4) * s, lineCap: .round, lineJoin: .round))
            InkyTentacleShape(index: i, curl: curl)
                .stroke(P.tentacle, style: StrokeStyle(lineWidth: InkyTentacle.thickness * s, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 160 * s, height: 140 * s)
    }
}

/// Static ink cloud for snapshots.
struct InkCloud: View {
    let s: CGFloat

    var body: some View {
        ZStack {
            ForEach([(-7.0, 2.0, 8.0), (2, -4, 10), (9, 4, 7), (-2, 8, 6)], id: \.0) { x, y, r in
                Circle().fill(InkyPalette.inkCloud.opacity(0.8)).frame(width: 2 * r * s, height: 2 * r * s).offset(x: x * s, y: y * s)
            }
        }
    }
}

/// Static bubbles for snapshots, in place of the sleepy "z".
struct InkyBubbles: View {
    let s: CGFloat

    var body: some View {
        ZStack {
            ForEach([(0.0, 0.0, 7.0), (8, -14, 5), (2, -26, 4)], id: \.0) { x, y, d in
                Circle().fill(InkyPalette.bubble.opacity(0.5))
                    .overlay(Circle().stroke(InkyPalette.outline.opacity(0.7), lineWidth: 1 * s))
                    .frame(width: d * s, height: d * s)
                    .offset(x: x * s, y: y * s)
            }
        }
    }
}
