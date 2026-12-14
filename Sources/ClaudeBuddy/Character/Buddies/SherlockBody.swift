import SwiftUI

enum SherlockPalette {
    // Tan houndstooth tweed, for the deerstalker and the Inverness cape.
    static let tweedTop = Color(red: 0.82, green: 0.69, blue: 0.49)
    static let tweedBottom = Color(red: 0.67, green: 0.53, blue: 0.35)
    static let tweedLight = Color(red: 0.93, green: 0.84, blue: 0.66)
    static let tweedDark = Color(red: 0.45, green: 0.33, blue: 0.21)
    static let check = Color(red: 0.36, green: 0.25, blue: 0.15)
    static let hair = Color(red: 0.20, green: 0.15, blue: 0.12)
    static let skinTop = Color(red: 0.99, green: 0.88, blue: 0.79)
    static let skinBottom = Color(red: 0.95, green: 0.80, blue: 0.70)
    static let skinShade = Color(red: 0.80, green: 0.60, blue: 0.52)
    static let lip = Color(red: 0.55, green: 0.32, blue: 0.29)
    static let eye = Color(red: 0.22, green: 0.27, blue: 0.34)
    static let outline = Color(red: 0.30, green: 0.20, blue: 0.12)
    static let shirt = Color(red: 0.97, green: 0.96, blue: 0.93)
    static let cravat = Color(red: 0.24, green: 0.24, blue: 0.30)
    static let trousers = Color(red: 0.30, green: 0.30, blue: 0.33)
    static let shoes = Color(red: 0.18, green: 0.13, blue: 0.10)
    static let brass = Color(red: 0.92, green: 0.74, blue: 0.34)
    static let brassDark = Color(red: 0.62, green: 0.45, blue: 0.16)
    static let glass = Color(red: 0.78, green: 0.92, blue: 1.0)
    static let handle = Color(red: 0.32, green: 0.20, blue: 0.12)
    // The calabash pipe: a golden gourd with a white meerschaum cup and a black stem.
    static let gourd = Color(red: 0.89, green: 0.64, blue: 0.29)
    static let gourdDark = Color(red: 0.66, green: 0.42, blue: 0.16)
    static let meerschaum = Color(red: 0.98, green: 0.95, blue: 0.88)
    static let stem = Color(red: 0.13, green: 0.11, blue: 0.10)
    static let print = Color(red: 0.42, green: 0.33, blue: 0.26)
    static let bulb = Color(red: 1.0, green: 0.92, blue: 0.56)
    static let string = Color(red: 0.84, green: 0.26, blue: 0.24)
    static let puzzled = Color(red: 0.55, green: 0.42, blue: 0.80)
}

extension CharacterSpec {
    static let sherlock = CharacterSpec(
        name: "Sherlock Holmes", body: SherlockBody.self, icon: BuddyIcons.drawSherlock,
        leftEye: CGPoint(x: 67, y: 75), rightEye: CGPoint(x: 93, y: 75), eyeSize: CGSize(width: 10, height: 13),
        ink: SherlockPalette.eye,
        // The mouth shares the face with a pipe and a magnifying glass, so SherlockBody draws it.
        mouth: nil,
        zAnchor: CGPoint(x: 126, y: 22), dotsAnchor: CGPoint(x: 142, y: 28), badgeAnchor: CGPoint(x: 126, y: 30),
        // Tweed sleeves reaching out from under the cape; the waving one goes in front of it.
        arm: ArmSpec(size: CGSize(width: 11, height: 28),
                     leftShoulder: CGPoint(x: 57, y: 112), rightShoulder: CGPoint(x: 103, y: 112),
                     fill: SherlockPalette.tweedBottom, stroke: SherlockPalette.outline.opacity(0.6),
                     raisedAngle: 36, waveFrom: 30, waveTo: 64, wavesInFront: true,
                     hand: .round(fill: SherlockPalette.skinBottom, stroke: SherlockPalette.outline.opacity(0.4))))
}

extension BuddyIcons {
    /// Sherlock in profile, facing right: the deerstalker with its front and back peaks and the
    /// ear-flap bow on top, his hooked nose, the caped shoulders, and the curved calabash pipe.
    static func drawSherlock(_ cg: CGContext) {
        // Head in profile (brow, hooked nose, lips, chin), the neck, and the cape over the shoulders.
        cg.move(to: CGPoint(x: 4.6, y: 7.6))
        cg.addLine(to: CGPoint(x: 12.6, y: 7.6))
        cg.addLine(to: CGPoint(x: 13.0, y: 9.4))
        cg.addLine(to: CGPoint(x: 15.2, y: 11.9))
        cg.addLine(to: CGPoint(x: 13.4, y: 12.1))
        cg.addLine(to: CGPoint(x: 13.5, y: 12.9))
        cg.addLine(to: CGPoint(x: 12.9, y: 13.4))
        cg.addQuadCurve(to: CGPoint(x: 11.2, y: 14.7), control: CGPoint(x: 13.0, y: 14.7))
        cg.addLine(to: CGPoint(x: 10.4, y: 14.7))
        cg.addLine(to: CGPoint(x: 10.4, y: 15.4))
        cg.addLine(to: CGPoint(x: 13.4, y: 18))
        cg.addLine(to: CGPoint(x: 1.2, y: 18))
        cg.addLine(to: CGPoint(x: 4.2, y: 14.6))
        cg.addQuadCurve(to: CGPoint(x: 4.6, y: 7.6), control: CGPoint(x: 3.2, y: 11))
        cg.closePath()
        cg.fillPath()
        // The deerstalker: a domed crown with a peak out the front and another out the back.
        cg.move(to: CGPoint(x: 4.0, y: 8.0))
        cg.addCurve(to: CGPoint(x: 8.8, y: 2.4), control1: CGPoint(x: 4.0, y: 4.4), control2: CGPoint(x: 6.0, y: 2.4))
        cg.addCurve(to: CGPoint(x: 13.6, y: 8.0), control1: CGPoint(x: 11.6, y: 2.4), control2: CGPoint(x: 13.6, y: 4.6))
        cg.closePath()
        cg.fillPath()
        for (base, tip, under) in [(CGPoint(x: 12.4, y: 6.6), CGPoint(x: 17.6, y: 8.6), CGPoint(x: 12.8, y: 8.8)),
                                   (CGPoint(x: 5.2, y: 6.6), CGPoint(x: 0.4, y: 9.4), CGPoint(x: 4.6, y: 8.8))] {
            cg.move(to: base)
            cg.addQuadCurve(to: tip, control: CGPoint(x: (base.x + tip.x) / 2, y: base.y))
            cg.addLine(to: under)
            cg.closePath()
            cg.fillPath()
        }
        // The ear flaps tied up in a bow on the crown.
        leaf(cg, center: CGPoint(x: 7.6, y: 2.2), angle: 0.4, width: 3)
        leaf(cg, center: CGPoint(x: 10.0, y: 2.2), angle: -0.4, width: 3)
        cg.fillPath()
        cg.setBlendMode(.clear)
        // The hat band, setting the hat off the head, and his eye under the brim.
        cg.setLineWidth(0.7)
        cg.move(to: CGPoint(x: 4.6, y: 8.4))
        cg.addLine(to: CGPoint(x: 12.9, y: 8.4))
        cg.strokePath()
        cg.fillEllipse(in: CGRect(x: 10.9, y: 9.5, width: 1.3, height: 1.3))
        // A gap around the pipe, so it stands off his chin.
        cg.setLineWidth(2.2)
        cg.move(to: CGPoint(x: 13.4, y: 13.5))
        cg.addQuadCurve(to: CGPoint(x: 15.4, y: 15.4), control: CGPoint(x: 14.2, y: 15.2))
        cg.strokePath()
        cg.setBlendMode(.normal)
        // The calabash pipe: a curved stem from his lips down into a cupped gourd bowl.
        cg.setLineWidth(0.9)
        cg.move(to: CGPoint(x: 13.2, y: 13.2))
        cg.addQuadCurve(to: CGPoint(x: 15.4, y: 15.4), control: CGPoint(x: 14.0, y: 15.2))
        cg.strokePath()
        cg.move(to: CGPoint(x: 14.6, y: 13.6))
        cg.addLine(to: CGPoint(x: 17.8, y: 13.6))
        cg.addQuadCurve(to: CGPoint(x: 16.0, y: 17.2), control: CGPoint(x: 17.8, y: 17.0))
        cg.addQuadCurve(to: CGPoint(x: 14.6, y: 13.6), control: CGPoint(x: 14.4, y: 16.2))
        cg.closePath()
        cg.fillPath()
    }
}

/// Sherlock's outlines on the 160×140 canvas (or, for the pipe bowl, filling its frame).
struct SherlockShape: Shape {
    enum Part { case crown, crownSeams, peak, flaps, hair, cape, capeSeams, capeCollar, coat, shirtCollar, nose, smile, puzzledMouth, bowl, bowlCup }

    var part: Part

    func path(in r: CGRect) -> Path {
        let p = r.canvasPoint
        let u = r.unitPoint
        var path = Path()
        switch part {
        case .crown:
            // A soft dome sitting low over the brow, a little wider than the head.
            path.move(to: p(43, 58))
            path.addCurve(to: p(80, 18), control1: p(40, 34), control2: p(55, 18))
            path.addCurve(to: p(117, 58), control1: p(105, 18), control2: p(120, 34))
            path.addQuadCurve(to: p(43, 58), control: p(80, 48))
            path.closeSubpath()
        case .crownSeams:
            // Six panels meeting at the button.
            for (x, c) in [(52.0, 58.0), (66, 69), (94, 91), (108, 102)] {
                path.move(to: p(80, 20))
                path.addQuadCurve(to: p(x, 52), control: p(c, 26))
            }
            path.move(to: p(80, 20))
            path.addLine(to: p(80, 50))
        case .peak:
            // The front peak, curving down over the forehead.
            path.move(to: p(51, 53))
            path.addQuadCurve(to: p(109, 53), control: p(80, 45))
            path.addQuadCurve(to: p(80, 64), control: p(106, 62))
            path.addQuadCurve(to: p(51, 53), control: p(54, 62))
            path.closeSubpath()
        case .flaps:
            // Ear flaps hanging down either side of the face, rounded at the bottom.
            for side: CGFloat in [-1, 1] {
                func m(_ x: CGFloat, _ y: CGFloat) -> CGPoint { p(80 + side * x, y) }
                path.move(to: m(37, 50))
                path.addQuadCurve(to: m(36, 82), control: m(40, 66))
                path.addQuadCurve(to: m(25, 86), control: m(32, 88))
                path.addQuadCurve(to: m(24, 56), control: m(22, 70))
                path.closeSubpath()
            }
        case .hair:
            // Dark, neatly combed hair at the temples, between the flaps and the peak.
            for side: CGFloat in [-1, 1] {
                func m(_ x: CGFloat, _ y: CGFloat) -> CGPoint { p(80 + side * x, y) }
                path.move(to: m(26, 58))
                path.addQuadCurve(to: m(20, 60), control: m(23, 58))
                path.addQuadCurve(to: m(23.5, 75), control: m(19.5, 68))
                path.addQuadCurve(to: m(26, 58), control: m(25, 66))
                path.closeSubpath()
            }
        case .cape:
            // The Inverness cape: from the collar it bells out over the shoulders to a curved hem.
            path.move(to: p(68, 100))
            path.addCurve(to: p(40, 124), control1: p(54, 100), control2: p(42, 110))
            path.addQuadCurve(to: p(80, 125), control: p(58, 130))
            path.addQuadCurve(to: p(120, 124), control: p(102, 130))
            path.addCurve(to: p(92, 100), control1: p(118, 110), control2: p(106, 100))
            path.closeSubpath()
        case .capeSeams:
            // The cape's two halves meet down the front, a fold falling from each shoulder.
            path.move(to: p(80, 104))
            path.addLine(to: p(80, 126))
            for side: CGFloat in [-1, 1] {
                path.move(to: p(80 + side * 18, 104))
                path.addQuadCurve(to: p(80 + side * 26, 126), control: p(80 + side * 20, 116))
            }
        case .capeCollar:
            // A turned-down collar, its points lying on the cape.
            for side: CGFloat in [-1, 1] {
                func m(_ x: CGFloat, _ y: CGFloat) -> CGPoint { p(80 + side * x, y) }
                path.move(to: m(3, 99.5))
                path.addLine(to: m(15, 99.5))
                path.addQuadCurve(to: m(18, 105), control: m(18.5, 101.5))
                path.addLine(to: m(9, 111))
                path.closeSubpath()
            }
        case .coat:
            // The long coat under the cape; only its skirt shows below the hem.
            path.move(to: p(56, 112))
            path.addLine(to: p(104, 112))
            path.addLine(to: p(106, 129.5))
            path.addQuadCurve(to: p(103, 131.5), control: p(106, 131.5))
            path.addLine(to: p(57, 131.5))
            path.addQuadCurve(to: p(54, 129.5), control: p(54, 131.5))
            path.closeSubpath()
        case .shirtCollar:
            for side: CGFloat in [-1, 1] {
                func m(_ x: CGFloat, _ y: CGFloat) -> CGPoint { p(80 + side * x, y) }
                path.move(to: m(1, 100))
                path.addLine(to: m(8, 98.5))
                path.addLine(to: m(6.5, 105))
                path.closeSubpath()
            }
        case .nose:
            // A long, sharp nose with a little hook at the tip.
            path.move(to: p(79.5, 75))
            path.addQuadCurve(to: p(84, 87), control: p(81, 82))
            path.addQuadCurve(to: p(78.5, 88.5), control: p(82.5, 89.5))
        case .smile:
            // A satisfied, closed smile, tucked up at the left corner.
            path.move(to: p(71, 93))
            path.addQuadCurve(to: p(86, 94.5), control: p(78, 99))
            path.move(to: p(71, 93))
            path.addLine(to: p(69.5, 91.5))
        case .puzzledMouth:
            path.move(to: p(72, 96))
            path.addQuadCurve(to: p(77, 94.5), control: p(74.5, 93.5))
            path.addQuadCurve(to: p(82, 95), control: p(79.5, 96.5))
            path.addQuadCurve(to: p(87, 93.5), control: p(84.5, 93.5))
        case .bowl:
            // The gourd: wide at the cup, curling down to a rounded heel where the stem joins.
            path.move(to: u(0.0, 0.18))
            path.addLine(to: u(1.0, 0.18))
            path.addCurve(to: u(0.42, 1.0), control1: u(1.0, 0.70), control2: u(0.80, 1.0))
            path.addCurve(to: u(0.0, 0.18), control1: u(0.10, 1.0), control2: u(0.0, 0.60))
            path.closeSubpath()
        case .bowlCup:
            path.addEllipse(in: CGRect(x: u(0.04, 0).x, y: u(0, 0.04).y, width: 0.92 * r.width, height: 0.28 * r.height))
        }
        return path
    }
}

/// A houndstooth weave: a small square on every cell with a tooth off two of its corners.
struct SherlockCheck: Shape {
    /// Cell size in canvas units.
    var cell: CGFloat = 5.4

    func path(in r: CGRect) -> Path {
        let s = r.width / 160
        let c = cell * s
        var path = Path()
        var y = r.minY
        while y < r.maxY {
            var x = r.minX
            while x < r.maxX {
                path.addRect(CGRect(x: x, y: y, width: c / 2, height: c / 2))
                path.move(to: CGPoint(x: x + c / 2, y: y))
                path.addLine(to: CGPoint(x: x + c * 0.8, y: y))
                path.addLine(to: CGPoint(x: x + c / 2, y: y + c * 0.3))
                path.closeSubpath()
                path.move(to: CGPoint(x: x, y: y + c / 2))
                path.addLine(to: CGPoint(x: x + c * 0.3, y: y + c / 2))
                path.addLine(to: CGPoint(x: x, y: y + c * 0.8))
                path.closeSubpath()
                x += c
            }
            y += c
        }
        return path
    }
}

/// A shoe print: a broad sole and a separate heel, toe pointing up the frame.
struct SherlockPrint: View {
    var color = SherlockPalette.print

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Ellipse().fill(color).frame(width: w, height: h * 0.6).position(x: w / 2, y: h * 0.3)
                Ellipse().fill(color).frame(width: w * 0.78, height: h * 0.3).position(x: w / 2, y: h * 0.84)
            }
        }
    }
}

/// Sherlock Holmes: the tan houndstooth deerstalker with its ear flaps down, a matching Inverness
/// cape over a long coat, a sharp nose, a calabash pipe and a brass magnifying glass. He dozes with
/// his fingers steepled, follows footprints through the glass while working, has an "Elementary!"
/// light-bulb moment with his pipe when done, raises an eyebrow and waves when he needs you, and
/// stands puzzled at a question mark of footprints leading nowhere on errors.
struct SherlockBody: BuddyBody {
    let pose: Pose
    private let spec = CharacterSpec.sherlock
    private typealias P = SherlockPalette

    var body: some View {
        let s = pose.s
        let state = pose.state
        let full = CGSize(width: 160 * s, height: 140 * s)
        let uhOh = state == .attention && pose.isError
        ZStack {
            if state == .working { trailingPrints }
            if uhOh { questionTrail }
            if state == .finished { eureka }

            // Legs and shoes under the coat.
            ForEach([70.0, 90.0], id: \.self) { x in
                Rectangle().fill(P.trousers).unit(x, 130, 9, 6, s)
                Capsule().fill(P.shoes).unit(x + (x < 80 ? -1.5 : 1.5), 133, 17, 6.5, s)
            }
            SherlockShape(part: .coat).fill(LinearGradient(colors: [P.tweedBottom, P.tweedDark], startPoint: .top, endPoint: .bottom))
                .overlay(SherlockShape(part: .coat).stroke(P.outline.opacity(0.5), lineWidth: 1 * s))
                .frame(width: full.width, height: full.height)
            Rectangle().fill(P.tweedDark).unit(80, 128, 1.2, 7, s)

            // Hands peeking out from under the cape when they're not busy.
            ForEach([true, false], id: \.self) { left in
                if pose.arm(left: left, spec: spec) == .rest && state != .idle && !(state == .working && !left) {
                    hand.unit(left ? 47 : 113, 125.5, 9, 9, s)
                }
            }

            cape
            raisedSleeves
            raisedHands

            // Head: face, sharp nose, then the deerstalker over it.
            Ellipse()
                .fill(LinearGradient(colors: [P.skinTop, P.skinBottom], startPoint: .top, endPoint: .bottom))
                .overlay(Ellipse().stroke(P.outline.opacity(0.4), lineWidth: 1.2 * s))
                .unit(80, 72, 64, 66, s)
            SherlockShape(part: .hair).fill(P.hair)
                .frame(width: full.width, height: full.height)
            ForEach([60.0, 100.0], id: \.self) { x in
                Ellipse().fill(Color(red: 1, green: 0.55, blue: 0.55).opacity(state == .idle ? 0.12 : 0.18)).unit(x, 87, 10, 5, s)
            }
            SherlockShape(part: .nose)
                .stroke(P.skinShade, style: StrokeStyle(lineWidth: 1.8 * s, lineCap: .round, lineJoin: .round))
                .frame(width: full.width, height: full.height)
            eyes
            brows
            mouth
            cap

            if state == .finished { pipe }
            if state == .idle { steepledHands }
            if state == .working { magnifier }
        }
        .frame(width: 160 * s, height: 140 * s)
    }

    // MARK: Tweed

    /// A part filled with the tan houndstooth, softly lit from above.
    private func tweed(_ part: SherlockShape.Part, top: Color = P.tweedTop, bottom: Color = P.tweedBottom) -> some View {
        let s = pose.s
        let full = CGSize(width: 160 * s, height: 140 * s)
        return ZStack {
            ZStack {
                Rectangle().fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
                SherlockCheck().fill(P.check.opacity(0.36))
            }
            .frame(width: full.width, height: full.height)
            .clipShape(SherlockShape(part: part))
            SherlockShape(part: part).stroke(P.outline.opacity(0.55), style: StrokeStyle(lineWidth: 1.1 * s, lineJoin: .round))
        }
        .frame(width: full.width, height: full.height)
    }

    /// The deerstalker: flaps down, crown with stitched panels and a button, peak over the brow.
    private var cap: some View {
        let s = pose.s
        let full = CGSize(width: 160 * s, height: 140 * s)
        return ZStack {
            tweed(.flaps, top: P.tweedTop, bottom: P.tweedBottom)
            // Tie strings dangling from the flaps.
            ForEach([-1.0, 1.0], id: \.self) { side in
                Path { p in
                    p.move(to: CGPoint(x: (80 + side * 31) * s, y: 86 * s))
                    p.addQuadCurve(to: CGPoint(x: (80 + side * 30) * s, y: 95 * s), control: CGPoint(x: (80 + side * 33.5) * s, y: 91 * s))
                }
                .stroke(P.tweedDark, style: StrokeStyle(lineWidth: 1.2 * s, lineCap: .round))
                .frame(width: full.width, height: full.height)
            }
            tweed(.crown)
            SherlockShape(part: .crownSeams)
                .stroke(P.tweedDark.opacity(0.55), style: StrokeStyle(lineWidth: 0.9 * s, lineCap: .round))
                .frame(width: full.width, height: full.height)
                .clipShape(SherlockShape(part: .crown))
            Ellipse().fill(RadialGradient(colors: [.white.opacity(0.35), .white.opacity(0)], center: .center, startRadius: 0, endRadius: 12 * s))
                .unit(63, 32, 24, 11, s, rotation: -25)
            Circle().fill(P.tweedDark).overlay(Circle().stroke(P.outline.opacity(0.6), lineWidth: 0.8 * s))
                .unit(80, 19, 6, 6, s)
            tweed(.peak, top: P.tweedLight, bottom: P.tweedTop)
                .shadow(color: P.outline.opacity(0.35), radius: 0, x: 0, y: 1.2 * s)
        }
    }

    /// The Inverness cape over the coat, with its collar, the shirt collar and a dark cravat.
    private var cape: some View {
        let s = pose.s
        let full = CGSize(width: 160 * s, height: 140 * s)
        return ZStack {
            tweed(.cape)
            SherlockShape(part: .capeSeams)
                .stroke(P.tweedDark.opacity(0.6), style: StrokeStyle(lineWidth: 1 * s, lineCap: .round))
                .frame(width: full.width, height: full.height)
            ForEach([110.0, 118.0], id: \.self) { y in
                Circle().fill(P.tweedDark).overlay(Circle().stroke(P.outline.opacity(0.5), lineWidth: 0.6 * s))
                    .unit(83.5, y, 3, 3, s)
            }
            SherlockShape(part: .shirtCollar).fill(P.shirt)
                .overlay(SherlockShape(part: .shirtCollar).stroke(P.outline.opacity(0.3), lineWidth: 0.7 * s))
                .frame(width: full.width, height: full.height)
            // The cravat knot and its tails.
            RoundedRectangle(cornerRadius: 1.5 * s).fill(P.cravat).unit(80, 104, 6, 5, s)
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(P.cravat).unit(80 + side * 1.8, 108.5, 3.6, 7, s, rotation: side * -14)
            }
            tweed(.capeCollar, top: P.tweedLight, bottom: P.tweedTop)
                .shadow(color: P.outline.opacity(0.4), radius: 0, x: 0, y: 1.2 * s)
        }
    }

    /// A tweed sleeve with a white shirt cuff at the hand end.
    private func sleeve(cuffAt end: Alignment) -> some View {
        let s = pose.s
        let across = end == .leading || end == .trailing
        return ZStack(alignment: end) {
            Capsule().fill(LinearGradient(colors: [P.tweedTop, P.tweedBottom], startPoint: .top, endPoint: .bottom))
            SherlockCheck(cell: 4).fill(P.check.opacity(0.28))
            Rectangle().fill(P.shirt)
                .frame(width: across ? 2.6 * s : nil, height: across ? nil : 2.6 * s)
        }
        .clipShape(Capsule())
        .overlay(Capsule().stroke(P.outline.opacity(0.55), lineWidth: 1.1 * s))
    }

    private var hand: some View {
        let s = pose.s
        return Circle().fill(P.skinBottom).overlay(Circle().stroke(P.outline.opacity(0.4), lineWidth: 1 * s))
    }

    // MARK: Face

    /// Shut while dozing, one magnified through the glass while working, smug arcs when done.
    @ViewBuilder private var eyes: some View {
        let s = pose.s
        let state = pose.state
        let eyesAt = [spec.leftEye, spec.rightEye]
        let w = spec.eyeSize.width * s, h = spec.eyeSize.height * s
        switch state {
        case .idle:
            ForEach(eyesAt, id: \.x) { eye in
                HappyEyeShape()
                    .stroke(P.eye, style: StrokeStyle(lineWidth: 2 * s, lineCap: .round))
                    .rotationEffect(.degrees(180))
                    .unit(eye.x, eye.y + 1, 10, 3.5, s)
            }
        case .finished:
            ForEach(eyesAt, id: \.x) { eye in
                BuddyEye(width: w, height: h, openness: 1, happy: true, color: P.eye)
                    .position(x: eye.x * s, y: (eye.y - 1) * s)
            }
        case .working:
            // Only the left eye; the right one is drawn big inside the lens.
            BuddyEye(width: w, height: h, openness: pose.blink ? 0.08 : 0.62, color: P.eye)
                .position(x: (spec.leftEye.x + 1.5) * s, y: (spec.leftEye.y + 1) * s)
        case .attention:
            let error = pose.isError
            ForEach(Array(eyesAt.enumerated()), id: \.offset) { i, eye in
                // The eyebrow-raised side opens wider.
                let wide: CGFloat = i == (error ? 0 : 1) ? 1.18 : 1.0
                BuddyEye(width: w * wide, height: h * wide, openness: pose.blink ? 0.08 : (wide > 1 ? 1 : 0.82), color: P.eye)
                    .position(x: eye.x * s, y: eye.y * s)
            }
        }
    }

    /// Thin dark brows: furrowed while working, one arched high when he needs you.
    private var brows: some View {
        let s = pose.s
        let state = pose.state
        let error = state == .attention && pose.isError
        // (left y, left angle, right y, right angle)
        let (ly, la, ry, ra): (CGFloat, Double, CGFloat, Double) = switch state {
        case .idle: (67.5, 4, 67.5, -4)
        case .working: (66.5, 14, 66.5, -14)
        case .finished: (65.5, -6, 65.5, 6)
        case .attention: error ? (62.5, -18, 67.5, 8) : (67, 6, 61.5, -20)
        }
        return ZStack {
            Capsule().fill(P.hair).unit(66, ly, 12, 2.6, s, rotation: la)
            if state != .working {
                Capsule().fill(P.hair).unit(94, ry, 12, 2.6, s, rotation: ra)
            }
        }
    }

    @ViewBuilder private var mouth: some View {
        let s = pose.s
        let full = CGSize(width: 160 * s, height: 140 * s)
        switch pose.state {
        case .idle:
            Capsule().fill(P.lip).unit(79, 96, 6, 2, s)
        case .working:
            Ellipse().fill(P.lip).unit(77, 96, 4.5, 3.5, s)
        case .finished:
            SherlockShape(part: .smile)
                .stroke(P.lip, style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
                .frame(width: full.width, height: full.height)
        case .attention where pose.isError:
            SherlockShape(part: .puzzledMouth)
                .stroke(P.lip, style: StrokeStyle(lineWidth: 2 * s, lineCap: .round, lineJoin: .round))
                .frame(width: full.width, height: full.height)
        case .attention:
            // A small, intrigued "hm?".
            Ellipse().fill(P.lip).unit(80, 96, 5.5, 6.5, s)
        }
    }

    // MARK: Hands and arms

    /// Dozing: fingertips steepled under his chin, deep in thought.
    private var steepledHands: some View {
        let s = pose.s
        return ZStack {
            sleeve(cuffAt: .top).unit(67, 117, 10, 22, s, rotation: 52)
            sleeve(cuffAt: .top).unit(93, 117, 10, 22, s, rotation: -52)
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(P.skinBottom)
                    .overlay(Capsule().stroke(P.outline.opacity(0.45), lineWidth: 0.9 * s))
                    .unit(80 + side * 3.2, 104.5, 5.5, 13, s, rotation: side * 22)
            }
            // Finger lines along each hand.
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(P.skinShade.opacity(0.6)).unit(80 + side * 3.6, 104, 0.8, 7, s, rotation: side * 22)
            }
        }
    }

    /// Raised sleeves, drawn over the cape.
    private var raisedSleeves: some View {
        let s = pose.s
        return ForEach([true, false], id: \.self) { left in
            if case .raised(let angle) = pose.arm(left: left, spec: spec), let arm = spec.arm {
                let shoulder = left ? arm.leftShoulder : arm.rightShoulder
                sleeve(cuffAt: .top)
                    .frame(width: arm.size.width * s, height: arm.size.height * s)
                    .rotationEffect(.degrees(left ? -angle : angle), anchor: .bottom)
                    .position(x: shoulder.x * s, y: (shoulder.y - arm.size.height / 2) * s)
            }
        }
    }

    private var raisedHands: some View {
        let s = pose.s
        return ForEach([true, false], id: \.self) { left in
            if case .raised(let angle) = pose.arm(left: left, spec: spec), let arm = spec.arm {
                let shoulder = left ? arm.leftShoulder : arm.rightShoulder
                let a = angle * .pi / 180, reach = arm.size.height + 2
                hand.unit(shoulder.x + (left ? -1 : 1) * reach * sin(a), shoulder.y - reach * cos(a), 10, 10, s)
            }
        }
    }

    // MARK: Props

    /// Working: the brass magnifying glass held up to his right eye, which swims big in the lens.
    private var magnifier: some View {
        let s = pose.s
        let lens = CGPoint(x: 94, y: 75)
        let d: CGFloat = 27
        return ZStack {
            // His right arm comes up from under the cape to hold it.
            sleeve(cuffAt: .top).unit(111, 113, 10.5, 22, s, rotation: 26)
            Path { p in
                p.move(to: CGPoint(x: 102.5 * s, y: 85.5 * s))
                p.addLine(to: CGPoint(x: 117 * s, y: 102 * s))
            }
            .stroke(P.handle, style: StrokeStyle(lineWidth: 4.6 * s, lineCap: .round))
            .frame(width: 160 * s, height: 140 * s)
            Circle().fill(P.glass.opacity(0.5)).unit(lens.x, lens.y, d, d, s)
            // The magnified eye and brow, clipped to the glass.
            ZStack {
                Capsule().fill(P.hair).unit(lens.x + 0.5, lens.y - 13, 15, 3.4, s, rotation: -10)
                BuddyEye(width: 16 * s, height: 20 * s, openness: pose.blink ? 0.08 : 1, color: P.eye)
                    .position(x: (lens.x + 1) * s, y: (lens.y + 1.5) * s)
            }
            .frame(width: 160 * s, height: 140 * s)
            .mask(Circle().unit(lens.x, lens.y, d, d, s))
            // A glint across the glass, and the brass rim.
            Capsule().fill(.white.opacity(0.65)).unit(lens.x - 7, lens.y - 6, 3, 8, s, rotation: 40)
            Circle().stroke(LinearGradient(colors: [P.brass, P.brassDark], startPoint: .topLeading, endPoint: .bottomTrailing),
                            lineWidth: 3.2 * s)
                .unit(lens.x, lens.y, d, d, s)
            Capsule().fill(P.brassDark).unit(102, 86, 4, 6, s, rotation: -42)
            hand.unit(117, 101, 9.5, 9.5, s)
        }
    }

    /// Working: a line of shoe prints leading in from the left that he's following.
    private var trailingPrints: some View {
        let s = pose.s
        return ZStack {
            ForEach(Array([(9.0, 134.0), (22, 128.5), (35, 134)].enumerated()), id: \.offset) { i, at in
                SherlockPrint(color: P.print.opacity(0.4 + 0.15 * Double(i)))
                    .unit(at.0, at.1, 6, 11, s, rotation: 90)
            }
        }
    }

    /// Done: the calabash pipe in the corner of his smile (a prop; no smoke).
    private var pipe: some View {
        let s = pose.s
        return ZStack {
            Path { p in
                p.move(to: CGPoint(x: 85 * s, y: 94.5 * s))
                p.addQuadCurve(to: CGPoint(x: 97 * s, y: 106 * s), control: CGPoint(x: 93 * s, y: 95 * s))
            }
            .stroke(P.stem, style: StrokeStyle(lineWidth: 2.4 * s, lineCap: .round))
            .frame(width: 160 * s, height: 140 * s)
            SherlockShape(part: .bowl)
                .fill(LinearGradient(colors: [P.gourd, P.gourdDark], startPoint: .leading, endPoint: .trailing))
                .overlay(SherlockShape(part: .bowl).stroke(P.outline.opacity(0.5), lineWidth: 0.9 * s))
                .unit(101, 101.5, 11, 13, s, rotation: -8)
            SherlockShape(part: .bowlCup).fill(P.meerschaum)
                .overlay(SherlockShape(part: .bowlCup).stroke(P.outline.opacity(0.4), lineWidth: 0.8 * s))
                .unit(101, 101.5, 11, 13, s, rotation: -8)
            Capsule().fill(.white.opacity(0.5)).unit(98, 102, 1.6, 5, s, rotation: -8)
        }
    }

    /// Done: "Elementary!" — a bright idea over a little board of clues joined by red string.
    private var eureka: some View {
        let s = pose.s
        let lift: CGFloat = pose.celebrating ? -4 : 0
        let bulb = CGPoint(x: 25, y: 34 + lift)
        let clues: [CGPoint] = [CGPoint(x: 10, y: 64), CGPoint(x: 38, y: 74), CGPoint(x: 14, y: 98)]
        return ZStack {
            // Deduction lines: the clues joined up, all leading to the idea.
            Path { p in
                p.move(to: CGPoint(x: clues[0].x * s, y: clues[0].y * s))
                p.addLine(to: CGPoint(x: clues[1].x * s, y: clues[1].y * s))
                p.addLine(to: CGPoint(x: clues[2].x * s, y: clues[2].y * s))
                p.addLine(to: CGPoint(x: clues[0].x * s, y: clues[0].y * s))
                for c in clues {
                    p.move(to: CGPoint(x: c.x * s, y: c.y * s))
                    p.addLine(to: CGPoint(x: bulb.x * s, y: (bulb.y + 10) * s))
                }
            }
            .stroke(P.string.opacity(0.75), style: StrokeStyle(lineWidth: 1 * s, lineCap: .round, dash: [2 * s, 1.6 * s]))
            .frame(width: 160 * s, height: 140 * s)
            ForEach(Array(clues.enumerated()), id: \.offset) { _, c in
                Circle().fill(P.string).overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 0.8 * s))
                    .unit(c.x, c.y, 4.5, 4.5, s)
            }
            // The light bulb, glowing, with rays.
            Circle().fill(P.bulb.opacity(0.35)).blur(radius: 3 * s).unit(bulb.x, bulb.y, 30, 30, s)
            ForEach([-150.0, -110, -70, -30, 10, 170], id: \.self) { angle in
                let a = angle * .pi / 180
                Capsule().fill(P.brass)
                    .unit(bulb.x + 13 * cos(a), bulb.y + 13 * sin(a), 5, 1.8, s, rotation: angle)
            }
            RoundedRectangle(cornerRadius: 1.5 * s).fill(Color(white: 0.6))
                .overlay(RoundedRectangle(cornerRadius: 1.5 * s).stroke(Color(white: 0.4), lineWidth: 0.8 * s))
                .unit(bulb.x, bulb.y + 8.5, 7, 5, s)
            Circle().fill(RadialGradient(colors: [.white, P.bulb], center: .center, startRadius: 0, endRadius: 7 * s))
                .overlay(Circle().stroke(P.brassDark.opacity(0.6), lineWidth: 0.8 * s))
                .unit(bulb.x, bulb.y, 14, 14, s)
            Path { p in
                p.move(to: CGPoint(x: (bulb.x - 2.5) * s, y: (bulb.y + 5) * s))
                p.addLine(to: CGPoint(x: (bulb.x - 2) * s, y: (bulb.y + 0.5) * s))
                p.addLine(to: CGPoint(x: (bulb.x + 2) * s, y: (bulb.y + 0.5) * s))
                p.addLine(to: CGPoint(x: (bulb.x + 2.5) * s, y: (bulb.y + 5) * s))
            }
            .stroke(P.brassDark, style: StrokeStyle(lineWidth: 0.9 * s, lineCap: .round, lineJoin: .round))
            .frame(width: 160 * s, height: 140 * s)
            if pose.celebrating {
                ForEach([(48.0, 20.0, 9.0), (8, 44, 7), (140, 70, 8)], id: \.0) { x, y, size in
                    Image(systemName: "sparkle").font(.system(size: size * s, weight: .bold))
                        .foregroundStyle(P.brass).position(x: x * s, y: y * s)
                }
            }
        }
    }

    /// Errors: a trail of footprints that curls into a question mark and stops dead.
    private var questionTrail: some View {
        let s = pose.s
        let trail: [CGPoint] = [(9, 66), (12, 53), (22, 45), (34, 47), (40, 58), (36, 70), (27, 79), (24, 91), (24, 103)]
            .map { CGPoint(x: $0.0, y: $0.1) }
        return ZStack {
            ForEach(trail.indices, id: \.self) { i in
                let a = trail[max(i - 1, 0)], b = trail[min(i + 1, trail.count - 1)]
                let heading = atan2(b.y - a.y, b.x - a.x) * 180 / .pi + 90
                let side: CGFloat = i % 2 == 0 ? -1 : 1
                let n = CGPoint(x: -(b.y - a.y), y: b.x - a.x)
                let len = max(sqrt(n.x * n.x + n.y * n.y), 0.01)
                SherlockPrint(color: P.puzzled.opacity(0.55 + 0.05 * Double(i)))
                    .unit(trail[i].x + side * 2.6 * n.x / len, trail[i].y + side * 2.6 * n.y / len, 4.4, 8, s,
                          rotation: heading)
            }
            // The dot of the question mark: a pair of prints standing still.
            ForEach([-1.0, 1.0], id: \.self) { side in
                SherlockPrint(color: P.puzzled).unit(24 + side * 3, 120, 4.6, 8.4, s, rotation: 180)
            }
        }
    }
}
