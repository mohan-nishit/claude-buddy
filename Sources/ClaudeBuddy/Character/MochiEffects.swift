import SwiftUI

/// Static typing indicator for snapshots (the live one is `BuddyEffects.typingDots`).
struct TypingDots: View {
    let s: CGFloat

    var body: some View {
        HStack(spacing: 3 * s) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(MochiPalette.ink.opacity(0.65))
                    .frame(width: 5 * s, height: 5 * s)
                    .offset(y: [-2.0, 0.5, 2.0][i] * s)
            }
        }
        .padding(.horizontal, 7 * s)
        .padding(.vertical, 6 * s)
        .background(Capsule().fill(.white).shadow(color: .black.opacity(0.15), radius: 2 * s, y: s))
    }
}

/// One-shot confetti pop for a finished session; removes itself when done.
struct ConfettiBurst: View {
    let s: CGFloat
    @State private var burst = false
    @State private var faded = false
    @State private var done = false

    private struct Piece {
        let angle: Double
        let distance: CGFloat
        let color: Color
        let spin: Double
    }

    private static let colors: [Color] = [
        MochiPalette.alert, MochiPalette.leafLight,
        Color(red: 0.45, green: 0.72, blue: 0.98), Color(red: 1.0, green: 0.84, blue: 0.35),
        Color(red: 0.76, green: 0.60, blue: 0.95),
    ]

    private static let pieces: [Piece] = (0..<12).map { i in
        Piece(angle: -165 + Double(i) * 13.6,
              distance: 44 + CGFloat((i * 7) % 5) * 6,
              color: colors[i % colors.count],
              spin: i.isMultiple(of: 2) ? 240 : -240)
    }

    var body: some View {
        if !done {
            ZStack {
                ForEach(Self.pieces.indices, id: \.self) { i in
                    let piece = Self.pieces[i]
                    let rad = piece.angle * .pi / 180
                    RoundedRectangle(cornerRadius: 1.2 * s)
                        .fill(piece.color)
                        .frame(width: 6 * s, height: 3.5 * s)
                        .rotationEffect(.degrees(burst ? piece.spin : 0))
                        .offset(x: burst ? cos(rad) * piece.distance * s : 0,
                                y: burst ? (sin(rad) * piece.distance + 18) * s : 0)
                }
            }
            .opacity(faded ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 1.1)) { burst = true }
                withAnimation(.easeIn(duration: 0.45).delay(0.8)) { faded = true }
            }
            .task {
                try? await Task.sleep(for: .seconds(1.4))
                done = true
            }
        }
    }
}
