import SwiftUI

enum PricklePalette {
    static let green = Color(red: 0.53, green: 0.79, blue: 0.47)
    static let greenDark = Color(red: 0.35, green: 0.61, blue: 0.37)
    static let outline = Color(red: 0.26, green: 0.46, blue: 0.29)
    /// The trunk's gradient colour at arm height, so arms and trunk read as one plant.
    static let arm = Color(red: 0.45, green: 0.71, blue: 0.43)
    static let pot = Color(red: 0.88, green: 0.50, blue: 0.35)
    static let potDark = Color(red: 0.72, green: 0.36, blue: 0.25)
    static let rim = Color(red: 0.93, green: 0.58, blue: 0.42)
    static let spine = Color(red: 1.0, green: 0.97, blue: 0.86)
    static let petal = Color(red: 1.0, green: 0.56, blue: 0.70)
    static let flowerCenter = Color(red: 1.0, green: 0.84, blue: 0.35)
}

/// Prickle's arms: out from inside the trunk, a rounded elbow, then up. Canvas units (y down).
/// Shared by the SwiftUI drawing and the Core Animation wave, so the two always match.
enum CactusArm {
    static let thickness: CGFloat = 11

    /// Shoulder, elbow start, elbow control, elbow end, tip.
    static func points(right: Bool) -> [CGPoint] {
        right
            ? [CGPoint(x: 98, y: 78), CGPoint(x: 113, y: 78), CGPoint(x: 120, y: 78), CGPoint(x: 120, y: 71), CGPoint(x: 120, y: 56)]
            : [CGPoint(x: 62, y: 86), CGPoint(x: 47, y: 86), CGPoint(x: 40, y: 86), CGPoint(x: 40, y: 79), CGPoint(x: 40, y: 64)]
    }

    /// Where the arm leaves the trunk; it rocks about this point.
    static func pivot(right: Bool) -> CGPoint {
        right ? CGPoint(x: 104, y: 78) : CGPoint(x: 56, y: 86)
    }

    /// The arm's centre line, with `map` converting canvas points to the target space.
    static func path(right: Bool, map: (CGPoint) -> CGPoint) -> CGPath {
        let p = points(right: right).map(map)
        let path = CGMutablePath()
        path.move(to: p[0])
        path.addLine(to: p[1])
        path.addQuadCurve(to: p[3], control: p[2])
        path.addLine(to: p[4])
        return path
    }
}

struct CactusArmShape: Shape {
    let right: Bool

    func path(in rect: CGRect) -> Path {
        let s = rect.width / 160
        return Path(CactusArm.path(right: right) { CGPoint(x: rect.minX + $0.x * s, y: rect.minY + $0.y * s) })
    }
}

/// A flower pot: wider at the top.
struct PotShape: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - r.width * 0.1, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX + r.width * 0.1, y: r.maxY))
        path.closeSubpath()
        return path
    }
}

/// Prickle: a round cactus in a terracotta pot. Its bud blooms when a session is done.
struct PrickleBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.prickle
    private typealias P = PricklePalette

    var body: some View {
        let s = pose.s
        let green = LinearGradient(colors: [P.green, P.greenDark], startPoint: .top, endPoint: .bottom)
        ZStack {
            // Each arm is one L-shaped stroke from inside the trunk; the right one waves for attention.
            cactusArm(right: false, angle: 0)
            switch pose.arm(left: false, spec: spec) {
            case .rest: cactusArm(right: true, angle: 0)
            case .raised(let angle): cactusArm(right: true, angle: angle)
            case .hidden: EmptyView()   // live: BuddyEffects rocks it
            }

            let trunk = RoundedRectangle(cornerRadius: 26 * s, style: .continuous)
            trunk.fill(green)
                .overlay(trunk.stroke(P.outline.opacity(0.5), lineWidth: 1.2 * s))
                .unit(80, 70, 52, 68, s)
            ForEach([67.0, 93.0], id: \.self) { x in
                Capsule().fill(P.greenDark.opacity(0.35)).unit(x, 72, 2, 50, s)
            }
            ForEach(Self.spines.indices, id: \.self) { i in
                let (x, y, angle) = Self.spines[i]
                Capsule().fill(P.spine).unit(x, y, 1.4, 4.5, s, rotation: angle)
            }

            PotShape().fill(LinearGradient(colors: [P.pot, P.potDark], startPoint: .top, endPoint: .bottom))
                .unit(80, 121, 56, 28, s)
            RoundedRectangle(cornerRadius: 3 * s).fill(P.rim)
                .overlay(RoundedRectangle(cornerRadius: 3 * s).stroke(P.potDark.opacity(0.5), lineWidth: 1 * s))
                .unit(80, 105, 70, 11, s)

            flower
            BuddyFace(spec: spec, pose: pose)
        }
    }

    private static let spines: [(CGFloat, CGFloat, Double)] = [
        (60, 50, -30), (100, 50, 30), (58, 96, -20), (102, 94, 20), (68, 40, -15), (92, 40, 15),
    ]

    private func cactusArm(right: Bool, angle: Double) -> some View {
        let s = pose.s
        let pivot = CactusArm.pivot(right: right)
        return ZStack {
            CactusArmShape(right: right)
                .stroke(P.outline.opacity(0.5), style: StrokeStyle(lineWidth: (CactusArm.thickness + 2.4) * s, lineCap: .round, lineJoin: .round))
            CactusArmShape(right: right)
                .stroke(P.arm, style: StrokeStyle(lineWidth: CactusArm.thickness * s, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 160 * s, height: 140 * s)
        .rotationEffect(.degrees(angle), anchor: UnitPoint(x: pivot.x / 160, y: pivot.y / 140))
    }

    @ViewBuilder private var flower: some View {
        let s = pose.s
        if pose.state == .finished {
            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Ellipse().fill(P.petal)
                        .frame(width: 9 * s, height: 12 * s)
                        .offset(y: -7 * s)
                        .rotationEffect(.degrees(Double(i) * 72))
                }
                Circle().fill(P.flowerCenter).frame(width: 8 * s, height: 8 * s)
            }
            .scaleEffect(pose.celebrating ? 1.25 : 1)
            .position(x: 80 * s, y: 30 * s)
        } else {
            Ellipse().fill(P.greenDark).unit(80, 37, 11, 6, s)
            Ellipse().fill(P.petal).unit(80, 31, 8, pose.state == .idle ? 10 : 12, s)
        }
    }
}
