import SwiftUI

enum MochiPalette {
    static let bodyTop = Color(red: 1.00, green: 0.89, blue: 0.76)
    static let bodyBottom = Color(red: 0.97, green: 0.67, blue: 0.49)
    static let outline = Color(red: 0.84, green: 0.50, blue: 0.36)
    static let ink = Color(red: 0.23, green: 0.16, blue: 0.16)
    static let cheek = Color(red: 1.00, green: 0.50, blue: 0.58)
    static let tongue = Color(red: 1.00, green: 0.47, blue: 0.50)
    static let leafLight = Color(red: 0.64, green: 0.85, blue: 0.52)
    static let leafDark = Color(red: 0.35, green: 0.64, blue: 0.37)
    static let alert = Color(red: 0.98, green: 0.36, blue: 0.32)
}

/// A dumpling: rounded dome on top, widest near the bottom, soft flat-ish base.
struct DumplingShape: Shape {
    func path(in r: CGRect) -> Path {
        let p = r.unitPoint
        var path = Path()
        path.move(to: p(0.5, 0))
        path.addCurve(to: p(1.0, 0.70), control1: p(0.82, 0), control2: p(1.0, 0.34))
        path.addCurve(to: p(0.5, 1.0), control1: p(1.0, 0.93), control2: p(0.80, 1.0))
        path.addCurve(to: p(0.0, 0.70), control1: p(0.20, 1.0), control2: p(0.0, 0.93))
        path.addCurve(to: p(0.5, 0), control1: p(0.0, 0.34), control2: p(0.18, 0))
        path.closeSubpath()
        return path
    }
}

/// A pointed leaf whose tips touch the left and right edges of its frame.
struct LeafShape: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.midY))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.midY), control: CGPoint(x: r.midX, y: r.minY - r.height / 2))
        path.addQuadCurve(to: CGPoint(x: r.minX, y: r.midY), control: CGPoint(x: r.midX, y: r.maxY + r.height / 2))
        path.closeSubpath()
        return path
    }
}

/// A slightly curved sprout stem, drawn bottom to top.
struct StemShape: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.midX, y: r.maxY))
        path.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.65, y: r.minY),
                          control: CGPoint(x: r.minX + r.width * 0.05, y: r.midY))
        return path
    }
}

/// "^" eye for happy moments.
struct HappyEyeShape: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.maxY))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.9))
        return path
    }
}

/// The part of an eye below a drooping upper lid: the lid edge sits `visible` above the bottom
/// at the corners and sags `sag` lower in the middle. `edgeOnly` traces just the lid edge.
struct LidShape: Shape {
    var visible: CGFloat
    var sag: CGFloat
    var edgeOnly = false

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(visible, sag) }
        set { visible = newValue.first; sag = newValue.second }
    }

    func path(in r: CGRect) -> Path {
        let top = r.maxY - visible
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: top))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: top), control: CGPoint(x: r.midX, y: top + 2 * sag))
        if !edgeOnly {
            path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            path.closeSubpath()
        }
        return path
    }
}

/// Open "D" smile: flat top, round bottom.
struct JoyMouthShape: Shape {
    func path(in r: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: r.minX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        path.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height))
        path.closeSubpath()
        return path
    }
}

struct BuddyEye: View {
    let width: CGFloat
    let height: CGFloat
    var openness: CGFloat
    var happy = false
    var color: Color = MochiPalette.ink

    var body: some View {
        if happy {
            HappyEyeShape()
                .stroke(color, style: StrokeStyle(lineWidth: width * 0.26, lineCap: .round))
                .frame(width: width * 1.05, height: height * 0.42)
        } else {
            let visible = height * max(openness, 0.08)
            ZStack {
                Ellipse().fill(color)
                Circle().fill(.white)
                    .frame(width: width * 0.42, height: width * 0.42)
                    .offset(x: -width * 0.13, y: -height * 0.17)
                Circle().fill(.white.opacity(0.8))
                    .frame(width: width * 0.18, height: width * 0.18)
                    .offset(x: width * 0.17, y: height * 0.2)
            }
            .frame(width: width, height: height)
            // A lid closing from the top: keep only the bottom `visible` part of the eye.
            .mask(LidShape(visible: visible, sag: openness < 0.7 ? visible * 0.35 : 0))
            .overlay {
                if openness < 0.7 {
                    LidShape(visible: visible, sag: visible * 0.35, edgeOnly: true)
                        .stroke(color, style: StrokeStyle(lineWidth: max(width * 0.1, 1), lineCap: .round))
                }
            }
        }
    }
}

struct BuddyMouth: View {
    enum Style { case sleepy, focused, joy, surprised }

    let style: Style
    /// Canvas scale times the character's mouth size (1 = Mochi's).
    let s: CGFloat
    var color: Color = MochiPalette.ink

    var body: some View {
        switch style {
        case .sleepy:
            Ellipse().fill(color).frame(width: 5 * s, height: 4 * s)
        case .focused:
            Capsule().fill(color).frame(width: 8 * s, height: 2.4 * s)
        case .joy:
            ZStack {
                JoyMouthShape().fill(color)
                Ellipse().fill(MochiPalette.tongue)
                    .frame(width: 9 * s, height: 6 * s)
                    .offset(y: 3 * s)
            }
            .frame(width: 15 * s, height: 10 * s)
            .clipShape(JoyMouthShape())
        case .surprised:
            Ellipse().fill(color).frame(width: 8 * s, height: 10 * s)
        }
    }
}

extension View {
    /// Places a view on the buddy's 160×140 unit canvas: centre (x, y), size (w, h), scaled by `s`.
    func unit(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ s: CGFloat, rotation: Double = 0) -> some View {
        frame(width: w * s, height: h * s)
            .rotationEffect(.degrees(rotation))
            .position(x: x * s, y: y * s)
    }
}

extension CGRect {
    /// The point at fractions (x, y) of the rect: (0, 0) is the top-left corner, (1, 1) the
    /// bottom-right. For shapes drawn to fill their own frame.
    func unitPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: minX + x * width, y: minY + y * height)
    }

    /// The point (x, y) on the buddy's 160×140 canvas, for a shape that fills the whole canvas
    /// (the body's ZStack), so it can be drawn in the same units as everything else.
    func canvasPoint(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let s = width / 160
        return CGPoint(x: minX + x * s, y: minY + y * s)
    }
}
