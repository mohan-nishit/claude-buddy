import SwiftUI

/// Rounded rectangle with a small tail at the bottom centre, as one outline so it strokes cleanly.
struct BubbleShape: Shape {
    var radius: CGFloat = 12
    var tail: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        let bottom = rect.maxY - tail
        let r = min(radius, (bottom - rect.minY) / 2)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + r, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: bottom), radius: r)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: bottom), tangent2End: CGPoint(x: rect.minX, y: bottom), radius: r)
        path.addLine(to: CGPoint(x: rect.midX + tail, y: bottom))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX - tail, y: bottom))
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: bottom), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: r)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.minY), radius: r)
        path.closeSubpath()
        return path
    }
}

struct SpeechBubble: View {
    let title: String
    let subtitle: String
    let urgent: Bool

    var body: some View {
        let shape = BubbleShape()
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(urgent ? MochiPalette.alert : MochiPalette.ink)
            Text(subtitle)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(MochiPalette.ink.opacity(0.6))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 6 + shape.tail)
        .background(shape.fill(.white).shadow(color: .black.opacity(0.18), radius: 3, y: 1))
        .overlay(shape.stroke(urgent ? MochiPalette.alert : MochiPalette.ink.opacity(0.08), lineWidth: urgent ? 2 : 1))
        .frame(maxWidth: 220)
        .fixedSize()
    }
}

struct CountBadge: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18)
            .background(Capsule().fill(MochiPalette.alert))
            .overlay(Capsule().stroke(.white, lineWidth: 1.5))
    }
}
