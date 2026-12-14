import AppKit
import SwiftUI

extension Snapshot {
    /// `usage.png`: the context gauge and cost coin on several buddies (a pack buddy draws them the
    /// same way, as they're laid over the body), on light and dark, then the session list with context
    /// and cost, one session past a $5 cap, light and dark.
    static func usageSheet() -> CGImage? {
        // Each buddy's session, run through the same rules as live: a gauge past 80% unless the
        // buddy says "Done!" or "Need you!", and a coin past the cap.
        let cap = 5.0
        let scenes: [(BuddyCharacter, BuddyState, Double, Double)] = [
            (.mochi, .working, 84, 1.2), (.bolt, .working, 97, 7.5), (.inky, .idle, 88, 0.4),
            (.sherlock, .finished, 91, 6.1), (.prickle, .attention, 90, 0.9), (.puff, .working, 62, 0.3),
        ]
        let row = HStack(spacing: 4) {
            ForEach(scenes.indices, id: \.self) { i in
                let (character, state, percent, cost) = scenes[i]
                BuddyScene(character: character, state: state, project: "my-project",
                           waitingCount: state.isWaiting ? 1 : 0, height: 140,
                           usage: UsageOverlay.info(for: session(state: state, percent: percent, cost: cost), costCap: cap))
            }
        }
        let small = HStack(alignment: .bottom, spacing: 4) {
            ForEach(Settings.Size.allCases) { size in
                BuddyScene(character: .pip, state: .working, height: size.height,
                           usage: UsageOverlay.Info(contextPercent: 93, overCostCap: true))
            }
        }

        let domain = "dev.shivam.ClaudeBuddy.snapshot-usage"
        let defaults = UserDefaults(suiteName: domain)
        defaults?.removePersistentDomain(forName: domain)
        defer { defaults?.removePersistentDomain(forName: domain) }
        defaults?.set(true, forKey: Settings.CostCapKey.enabled)
        defaults?.set(cap, forKey: Settings.CostCapKey.amount)
        let store = listStore()
        let height = SessionListLayout.height(sessionCount: store.sessions.count)
        let list = SessionListView(store: store, onSelect: { _ in })
            .frame(width: SessionListLayout.width, height: height)
            .defaultAppStorage(defaults ?? .standard)

        let sheet = VStack(alignment: .leading, spacing: 0) {
            row.padding(12).background(Color(white: 0.94))
            row.padding(12).background(Color(white: 0.15))
            small.padding(12).frame(maxWidth: .infinity, alignment: .leading).background(Color(white: 0.94))
            HStack(spacing: 0) {
                list.padding(16).background(Color(white: 0.85)).environment(\.colorScheme, .light)
                list.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(white: 0.2)).environment(\.colorScheme, .dark)
            }
        }
        let renderer = ImageRenderer(content: sheet.fixedSize())
        renderer.scale = 1.5
        return renderer.cgImage
    }

    private static func session(state: BuddyState, percent: Double, cost: Double) -> SessionStore.Session {
        var session = SessionStore.Session(id: "s", cwd: "/code/my-project", changedAt: Date(), lastEventAt: Date())
        session.state = state
        session.contextPercent = percent
        session.costUSD = cost
        return session
    }

    /// Sessions with what their status lines reported: a nearly full context, one past the cap, one
    /// that has only reported its cost, and one that hasn't reported at all (an older install).
    private static func listStore() -> SessionStore {
        let store = SessionStore()
        let now = Date()
        let sessions: [(id: String, cwd: String, events: [String], minutesAgo: Double, percent: Double?, cost: Double?)] = [
            ("api", "/code/api-server", ["UserPromptSubmit"], 14, 86, 3.12),
            ("web", "/code/web-app", ["UserPromptSubmit", "Stop"], 2, 41, 7.80),
            ("docs", "/code/docs", ["UserPromptSubmit"], 1, nil, 0.06),
            ("old", "/code/legacy", ["UserPromptSubmit"], 6, nil, nil),
        ]
        for session in sessions {
            for event in session.events {
                let json = #"{"hook_event_name":"\#(event)","session_id":"\#(session.id)","cwd":"\#(session.cwd)"}"#
                if let e = try? JSONDecoder().decode(HookEvent.self, from: Data(json.utf8)) {
                    store.apply(e, now: now.addingTimeInterval(-session.minutesAgo * 60))
                }
            }
            store.applyStatus(StatusUpdate(sessionId: session.id, contextPercent: session.percent, costUSD: session.cost))
        }
        return store
    }
}
