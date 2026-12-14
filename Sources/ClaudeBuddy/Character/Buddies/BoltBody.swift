import SwiftUI

enum BoltPalette {
    static let steelLight = Color(red: 0.89, green: 0.92, blue: 0.96)
    static let steelDark = Color(red: 0.67, green: 0.73, blue: 0.81)
    static let outline = Color(red: 0.42, green: 0.48, blue: 0.58)
    static let screen = Color(red: 0.12, green: 0.15, blue: 0.24)
    static let glow = Color(red: 0.45, green: 0.92, blue: 1.0)

    /// The antenna light shows the state at a glance.
    static func light(_ state: BuddyState) -> Color {
        switch state {
        case .idle: Color(red: 0.55, green: 0.62, blue: 0.75)
        case .working: Color(red: 0.35, green: 0.65, blue: 1.0)
        case .finished: Color(red: 0.35, green: 0.85, blue: 0.45)
        case .attention: MochiPalette.alert
        }
    }
}

/// Bolt: a small boxy robot with a screen face and an antenna light.
struct BoltBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.bolt
    private typealias P = BoltPalette

    var body: some View {
        let s = pose.s
        ZStack {
            // Feet and resting arms sit behind the body.
            ForEach([60.0, 100.0], id: \.self) { x in
                RoundedRectangle(cornerRadius: 3 * s).fill(P.outline).unit(x, 132, 20, 7, s)
            }
            ForEach([true, false], id: \.self) { left in
                if pose.arm(left: left, spec: spec) == .rest {
                    Capsule().fill(P.steelDark)
                        .overlay(Capsule().stroke(P.outline, lineWidth: 1.2 * s))
                        .unit(left ? 29 : 131, 108, 10, 26, s, rotation: left ? 10 : -10)
                }
            }

            // Antenna: in the live app BuddyEffects lights the bulb; snapshots draw it lit here.
            Capsule().fill(P.outline).unit(80, 37, 3, 18, s)
            Circle().fill(pose.animated ? P.steelDark : P.light(pose.state))
                .overlay(Circle().stroke(P.outline, lineWidth: 1.2 * s))
                .unit(80, 25, 11, 11, s)
            ForEach([27.0, 133.0], id: \.self) { x in
                RoundedRectangle(cornerRadius: 2 * s).fill(P.outline).unit(x, 80, 6, 18, s)
            }

            let shell = RoundedRectangle(cornerRadius: 18 * s, style: .continuous)
            shell.fill(LinearGradient(colors: [P.steelLight, P.steelDark], startPoint: .top, endPoint: .bottom))
                .overlay(shell.stroke(P.outline, lineWidth: 1.4 * s))
                .unit(80, 88, 100, 86, s)
            Capsule().fill(.white.opacity(0.6)).unit(50, 51, 20, 4, s)
            ForEach([(38.0, 52.0), (122.0, 52.0), (38.0, 123.0), (122.0, 123.0)], id: \.0) { x, y in
                Circle().fill(P.outline.opacity(0.5)).unit(x, y, 4, 4, s)
            }
            ForEach([118.0, 123.0], id: \.self) { y in
                Capsule().fill(P.outline.opacity(0.4)).unit(80, y, 22, 2.5, s)
            }

            let screen = RoundedRectangle(cornerRadius: 12 * s, style: .continuous)
            screen.fill(P.screen)
                .overlay(screen.stroke(P.outline.opacity(0.6), lineWidth: 1.2 * s))
                .unit(80, 84, 78, 52, s)
            BuddyFace(spec: spec, pose: pose)
        }
    }
}
