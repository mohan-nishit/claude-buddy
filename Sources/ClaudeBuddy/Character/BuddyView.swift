import SwiftUI

/// The selected buddy in a given state. Everything is laid out on a 160×140 unit canvas and scaled by
/// `height / 140`, so it stays vector-crisp at any size.
///
/// This view draws the body, face and one-off effects (blinks, confetti, raised arms). Looping
/// motion is Core Animation outside SwiftUI (`BuddyMotion`, `BuddyEffects`); with `animated: false`
/// (snapshots) static stand-ins for those effects are drawn here instead.
/// The parent gives this view a new `.id` on every state change, so all @State resets and each
/// state's choreography starts fresh in `.task`.
struct BuddyView: View {
    let character: BuddyCharacter
    let state: BuddyState
    var isError = false
    let height: CGFloat
    var animated = true
    /// False leaves out the snapshot stand-ins (typing dots, "z"), for the mini clones' bare pose.
    var showsEffects = true

    @State private var blink = false
    @State private var celebrating: Bool

    init(character: BuddyCharacter, state: BuddyState, isError: Bool = false, height: CGFloat, animated: Bool = true,
         showsEffects: Bool = true) {
        self.character = character
        self.state = state
        self.isError = isError
        self.height = height
        self.animated = animated
        self.showsEffects = showsEffects
        _celebrating = State(initialValue: state == .finished)
    }

    var body: some View {
        let s = height / 140
        let spec = character.spec
        let pose = Pose(state: state, isError: isError, s: s, blink: blink, celebrating: celebrating, animated: animated)
        ZStack {
            // Live, BuddyEffects draws the glow beneath the waving arm.
            if state == .attention && !animated { glowRing(s) }
            RaisedArms(spec: spec, pose: pose)
            figure(pose)
            if animated {
                if state == .finished { ConfettiBurst(s: s).position(x: 80 * s, y: 60 * s) }
            } else if showsEffects {
                staticEffects(spec, s)
            }
        }
        .frame(width: 160 * s, height: 140 * s)
        .task { await choreograph() }
        .task { await blinkLoop() }
    }

    private func figure(_ pose: Pose) -> some View {
        AnyView(character.spec.body.init(pose: pose))
    }

    private func glowRing(_ s: CGFloat) -> some View {
        Ellipse()
            .fill(RadialGradient(colors: [MochiPalette.alert.opacity(0.4), MochiPalette.alert.opacity(0)],
                                 center: .center, startRadius: 20 * s, endRadius: 75 * s))
            .unit(80, 84, 160, 130, s)
    }

    /// Snapshot stand-ins for the Core Animation loops.
    @ViewBuilder
    private func staticEffects(_ spec: CharacterSpec, _ s: CGFloat) -> some View {
        switch state {
        case .idle where character == .inky:
            InkyBubbles(s: s).position(x: spec.zAnchor.x * s, y: spec.zAnchor.y * s)
        case .idle:
            Text("z")
                .font(.system(size: 14 * s, weight: .heavy, design: .rounded))
                .foregroundStyle(MochiPalette.outline)
                .position(x: (spec.zAnchor.x + 6) * s, y: (spec.zAnchor.y - 8) * s)
        case .working:
            TypingDots(s: s).position(x: spec.dotsAnchor.x * s, y: spec.dotsAnchor.y * s)
        default:
            EmptyView()
        }
    }

    private func choreograph() async {
        guard animated, state == .finished else { return }
        // Arms (and Puff's sun, Prickle's flower) stay up for the length of the celebration jump.
        try? await Task.sleep(for: .seconds(BuddyMotion.celebrationDuration + 0.3))
        if Task.isCancelled { return }
        withAnimation(.easeInOut(duration: 0.35)) { celebrating = false }
    }

    private func blinkLoop() async {
        guard animated, state != .finished else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2.5...5.5)))
            if Task.isCancelled { return }
            withAnimation(.easeIn(duration: 0.07)) { blink = true }
            try? await Task.sleep(for: .milliseconds(130))
            withAnimation(.easeOut(duration: 0.1)) { blink = false }
        }
    }
}
