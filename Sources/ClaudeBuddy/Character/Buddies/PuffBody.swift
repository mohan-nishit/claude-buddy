import SwiftUI

enum PuffPalette {
    static let top = Color.white
    static let bottom = Color(red: 0.88, green: 0.87, blue: 0.98)
    static let outline = Color(red: 0.64, green: 0.62, blue: 0.84)
    static let ink = Color(red: 0.25, green: 0.24, blue: 0.40)
    static let sun = Color(red: 1.0, green: 0.80, blue: 0.30)
    static let storm = Color(red: 0.60, green: 0.64, blue: 0.73)
    static let rain = Color(red: 0.45, green: 0.66, blue: 0.96)
}

/// A puffy cloud: overlapping circles over a flat, rounded base. Drawn on the full canvas.
struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 160
        var path = Path()
        for (x, y, r) in [(52.0, 100.0, 24.0), (64, 74, 24), (94, 68, 28), (114, 94, 22), (80, 92, 34)] {
            path.addEllipse(in: CGRect(x: (x - r) * s, y: (y - r) * s, width: 2 * r * s, height: 2 * r * s))
        }
        path.addRoundedRect(in: CGRect(x: 30 * s, y: 100 * s, width: 100 * s, height: 32 * s),
                            cornerSize: CGSize(width: 16 * s, height: 16 * s))
        return path
    }
}

/// Puff: a soft cloud. A sun peeks out when it's done; a little rain cloud appears on errors.
struct PuffBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.puff
    private typealias P = PuffPalette

    var body: some View {
        let s = pose.s
        ZStack {
            if pose.state == .finished {
                sun.offset(y: (pose.celebrating ? 10 : 0) * s)
            }

            // Stroke underneath the fill, so only the outer edge of the union shows.
            CloudShape().stroke(P.outline, lineWidth: 3 * s)
            CloudShape().fill(LinearGradient(colors: [P.top, P.bottom], startPoint: .top, endPoint: .bottom))
            Ellipse()
                .fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: 14 * s))
                .unit(70, 60, 28, 14, s, rotation: -20)

            BuddyFace(spec: spec, pose: pose)

            if pose.state == .attention && pose.isError && !pose.animated {
                // Live, BuddyEffects animates this rain cloud.
                StormCloud(s: s).position(x: 42 * s, y: 30 * s)
            }
        }
        .frame(width: 160 * s, height: 140 * s)
    }

    private var sun: some View {
        let s = pose.s
        return ZStack {
            ForEach(0..<8, id: \.self) { i in
                Capsule().fill(P.sun.opacity(0.9))
                    .frame(width: 3 * s, height: 7 * s)
                    .offset(y: -21 * s)
                    .rotationEffect(.degrees(Double(i) * 45))
            }
            Circle().fill(P.sun).frame(width: 28 * s, height: 28 * s)
        }
        .position(x: 38 * s, y: 50 * s)
    }
}

/// Static rain cloud for snapshots.
struct StormCloud: View {
    let s: CGFloat

    var body: some View {
        ZStack {
            ForEach([(-7.0, 2.0, 8.0), (1, -2, 10), (9, 2, 7)], id: \.0) { x, y, r in
                Circle().fill(PuffPalette.storm).frame(width: 2 * r * s, height: 2 * r * s).offset(x: x * s, y: y * s)
            }
            ForEach([-8.0, 0, 8], id: \.self) { x in
                Capsule().fill(PuffPalette.rain).frame(width: 2.2 * s, height: 6 * s).offset(x: x * s, y: 16 * s)
            }
        }
    }
}
