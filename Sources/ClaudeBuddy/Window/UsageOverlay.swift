import SwiftUI

// What the status line bridge reports (context window and cost, see Model/SessionUsage.swift), drawn
// over every buddy alike: on the buddy, a gauge when the context is getting full and a "$" coin past
// the cost cap; in the session list, "62% context · $1.40"; in Settings, the cost cap.

/// The gauge at the buddy's top left, where no buddy keeps its "z", typing dots, badge or waving arm,
/// and the coin at its bottom left, clear of the arm raised to celebrate. Sized in points like the
/// badge, so they read at every buddy size. Static (no animation), and only there while there's
/// something to say.
struct UsageOverlay: View {
    struct Info: Equatable {
        /// Shown as the gauge when set: the context in use, past `SessionStore.contextFullAt`.
        var contextPercent: Double?
        var overCostCap = false
    }

    let info: Info
    /// The buddy's scale (height / 140).
    let s: CGFloat

    /// What to show for the session the buddy shows. The gauge gives way to "Done!" and "Need you!",
    /// which matter more; the coin stays, small, until the session ends.
    static func info(for top: SessionStore.Session?, costCap: Double?) -> Info? {
        guard let top else { return nil }
        let info = Info(contextPercent: top.isContextFull && !top.state.isWaiting ? top.contextPercent : nil,
                        overCostCap: top.isOverCostCap(costCap))
        return info.contextPercent == nil && !info.overCostCap ? nil : info
    }

    var body: some View {
        ZStack {
            if let percent = info.contextPercent { ContextGauge(percent: percent).position(x: 24 * s, y: 32 * s) }
            if info.overCostCap { CostCoin().position(x: 22 * s, y: 122 * s) }
        }
        .allowsHitTesting(false)
    }
}

/// A ring filling up with the context in use, the number in the middle: orange, then red from 95%.
struct ContextGauge: View {
    let percent: Double

    var body: some View {
        let color = percent >= 95 ? MochiPalette.alert : Color(red: 0.96, green: 0.56, blue: 0.13)
        ZStack {
            Circle().fill(.white)
            Circle().stroke(Color.black.opacity(0.1), lineWidth: 3.5).padding(2.5)
            Circle()
                .trim(from: 0, to: min(1, percent / 100))
                .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(2.5)
            Text("\(Int(percent.rounded()))")
                .font(.system(size: 8.5, weight: .heavy, design: .rounded).monospacedDigit())
                .foregroundStyle(Color(white: 0.2))
        }
        .frame(width: 24, height: 24)
        .shadow(color: .black.opacity(0.18), radius: 1.5, y: 0.5)
        .help("\(Int(percent.rounded()))% of the context window in use")
    }
}

/// A gold coin with a "$" and a little frown: past the cost cap.
struct CostCoin: View {
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(red: 1, green: 0.85, blue: 0.36), Color(red: 0.95, green: 0.69, blue: 0.16)],
                                         startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(Color(red: 0.72, green: 0.48, blue: 0.05), lineWidth: 1.5)
            Text("$")
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(Color(red: 0.55, green: 0.34, blue: 0.02))
                .offset(y: -1.5)
            Frown()
                .stroke(Color(red: 0.55, green: 0.34, blue: 0.02), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                .frame(width: 6, height: 2.5)
                .offset(y: 5.5)
        }
        .frame(width: 19, height: 19)
        .shadow(color: .black.opacity(0.18), radius: 1.5, y: 0.5)
        .help("Past your cost cap")
    }

    private struct Frown: Shape {
        func path(in r: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: r.minX, y: r.maxY))
            path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height))
            return path
        }
    }
}

/// "62% context · $1.40" for a session row: orange from `contextFullAt`, the cost bold and orange
/// past the cap.
struct UsageLabel: View {
    let session: SessionStore.Session
    let costCap: Double?

    var body: some View {
        let full = session.isContextFull, over = session.isOverCostCap(costCap)
        HStack(spacing: 0) {
            if let percent = session.contextPercent {
                Text("\(Int(percent.rounded()))%")
                    .foregroundStyle(full ? Color.orange : Color.secondary)
                    .fontWeight(full ? .semibold : .regular)
            }
            if session.contextPercent != nil, session.costUSD != nil {
                Text(" · ").foregroundStyle(.secondary)
            }
            if let cost = session.costUSD {
                Text(SessionStore.Session.dollars(cost))
                    .foregroundStyle(over ? Color.orange : Color.secondary)
                    .fontWeight(over ? .bold : .regular)
            }
        }
        .font(.system(size: 11, design: .rounded).monospacedDigit())
        .lineLimit(1)
        .fixedSize()
        .help(helpText)
    }

    private var helpText: String {
        var parts: [String] = []
        if let percent = session.contextPercent { parts.append("\(Int(percent.rounded()))% of the context window in use") }
        if let cost = session.costUSD { parts.append("\(SessionStore.Session.dollars(cost)) so far (Claude Code's estimate)") }
        if session.isOverCostCap(costCap), let costCap { parts.append("past your \(SessionStore.Session.dollars(costCap)) cap") }
        return parts.joined(separator: ", ")
    }
}

/// The cost cap, for the Settings window's Alerts tab.
struct CostCapSection: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Section {
            Toggle(isOn: $settings.costCapEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Warn Past a Cost per Session")
                    Text("The session's row turns orange and the buddy shows a \"$\" coin")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            LabeledContent("Cap") {
                HStack(spacing: 4) {
                    Text("$")
                    TextField("Cap", value: $settings.costCapUSD, format: .number.precision(.fractionLength(0...2)))
                        .labelsHidden()
                        .multilineTextAlignment(.trailing)
                        .frame(width: 70)
                }
            }
            .disabled(!settings.costCapEnabled)
        } header: {
            Text("Cost")
        } footer: {
            Text("Needs the status line bridge, which install-hooks.sh adds. Costs are Claude Code's own estimate, at list price.")
                .font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
