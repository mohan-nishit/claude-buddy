import SwiftUI

enum PipPalette {
    static let top = Color(red: 1.0, green: 0.93, blue: 0.58)
    static let bottom = Color(red: 0.98, green: 0.79, blue: 0.32)
    static let outline = Color(red: 0.84, green: 0.60, blue: 0.22)
    static let wing = Color(red: 0.97, green: 0.76, blue: 0.28)
    static let ink = Color(red: 0.30, green: 0.20, blue: 0.12)
    static let beak = Color(red: 1.0, green: 0.58, blue: 0.22)
    static let beakDark = Color(red: 0.88, green: 0.43, blue: 0.14)
    static let cheek = Color(red: 1.0, green: 0.52, blue: 0.42)
}

/// Pip: a round lemon chick with a head tuft. Pecks while working, flaps when done.
struct PipBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.pip
    private typealias P = PipPalette

    var body: some View {
        let s = pose.s
        ZStack {
            ForEach([68.0, 92.0], id: \.self) { x in
                Capsule().fill(P.beak).unit(x, 133, 14, 5, s)
            }
            ForEach([(74.0, 44.0, -28.0, 13.0), (80, 41, 0, 15), (86, 44, 28, 13)], id: \.0) { x, y, angle, h in
                Ellipse().fill(P.bottom).unit(x, y, 6, h, s, rotation: angle)
            }

            Ellipse()
                .fill(LinearGradient(colors: [P.top, P.bottom], startPoint: .top, endPoint: .bottom))
                .overlay(Ellipse().stroke(P.outline.opacity(0.5), lineWidth: 1.2 * s))
                .unit(80, 90, 104, 88, s)
            Ellipse().fill(.white.opacity(0.35)).unit(80, 113, 60, 32, s)
            Ellipse()
                .fill(RadialGradient(colors: [.white.opacity(0.75), .white.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: 14 * s))
                .unit(58, 62, 28, 15, s, rotation: -30)

            ForEach([true, false], id: \.self) { left in
                if pose.arm(left: left, spec: spec) == .rest {
                    Ellipse().fill(P.wing)
                        .overlay(Ellipse().stroke(P.outline.opacity(0.6), lineWidth: 1.2 * s))
                        .unit(left ? 32 : 128, 102, 14, 28, s, rotation: left ? 18 : -18)
                }
            }

            BuddyFace(spec: spec, pose: pose)
            beak
        }
    }

    /// Closed while dozing or working; open when happy or calling for you.
    private var beak: some View {
        let s = pose.s
        let open = pose.state == .finished || pose.state == .attention
        return ZStack {
            Triangle(pointingDown: true).fill(P.beak)
                .frame(width: 12 * s, height: 7 * s)
                .offset(y: open ? -2 * s : 0)
            Triangle(pointingDown: true).fill(P.beakDark)
                .frame(width: 8 * s, height: 4 * s)
                .offset(y: open ? 5 * s : 3 * s)
        }
        .position(x: 80 * s, y: 95 * s)
    }
}

struct Triangle: Shape {
    var pointingDown: Bool

    func path(in r: CGRect) -> Path {
        var path = Path()
        if pointingDown {
            path.move(to: CGPoint(x: r.minX, y: r.minY))
            path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            path.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        } else {
            path.move(to: CGPoint(x: r.minX, y: r.maxY))
            path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            path.addLine(to: CGPoint(x: r.midX, y: r.minY))
        }
        path.closeSubpath()
        return path
    }
}
