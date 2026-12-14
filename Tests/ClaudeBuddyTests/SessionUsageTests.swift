import Foundation
import Testing
@testable import ClaudeBuddy

/// The status line bridge's reports (POST /status): parsing, routing, the store, and what's shown.
@MainActor
struct SessionUsageTests {
    let store = SessionStore()
    let json = ["content-type": "application/json"]

    func decode(_ body: String) -> StatusUpdate? {
        try? JSONDecoder().decode(StatusUpdate.self, from: Data(body.utf8))
    }

    func route(_ body: String, headers: [String: String]? = nil) -> HookServer.Route {
        HookServer.route(HookServer.Request(method: "POST", path: "/status", headers: headers ?? json, body: Data(body.utf8)))
    }

    // MARK: Parsing and routing

    @Test func decodesNumbers() throws {
        let update = try #require(decode(#"{"session_id":"abc","context_percent":62.4,"cost_usd":1.4}"#))
        #expect(update == StatusUpdate(sessionId: "abc", contextPercent: 62.4, costUSD: 1.4))
        #expect(decode(#"{"session_id":"abc","context_percent":8}"#) == StatusUpdate(sessionId: "abc", contextPercent: 8))
    }

    @Test func dropsOddNumbersButKeepsTheRest() throws {
        let update = try #require(decode(#"{"session_id":"abc","context_percent":"62","cost_usd":-1}"#))
        #expect(update.contextPercent == nil && update.costUSD == nil)
        #expect(decode(#"{"session_id":"abc","context_percent":140}"#)?.contextPercent == 100)
        #expect(decode(#"{"session_id":"abc","cost_usd":null}"#)?.costUSD == nil)
        #expect(decode(#"{"context_percent":5}"#) == nil)
    }

    @Test func routesWithTheSameProtectionsAsEvents() {
        guard case .status(let update) = route(#"{"session_id":"abc","cost_usd":2}"#) else {
            Issue.record("expected status"); return
        }
        #expect(update.costUSD == 2)
        guard case .reject("415 Unsupported Media Type") = route(#"{"session_id":"abc"}"#, headers: ["content-type": "text/plain"]) else {
            Issue.record("expected 415"); return
        }
        guard case .reject("403 Forbidden") = route(#"{"session_id":"abc"}"#, headers: ["content-type": "application/json", "origin": "https://evil.example"]) else {
            Issue.record("expected 403"); return
        }
        guard case .reject("400 Bad Request") = route(#"{"session_id":""}"#) else { Issue.record("expected 400"); return }
        guard case .reject("400 Bad Request") = route("[1]") else { Issue.record("expected 400"); return }
        let get = HookServer.route(HookServer.Request(method: "GET", path: "/status", headers: [:], body: Data()))
        guard case .reject("404 Not Found") = get else { Issue.record("expected 404"); return }
    }

    // MARK: Store

    @Test func onlyForKnownSessions() {
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 50, costUSD: 1))
        #expect(store.sessions.isEmpty)
        store.apply(event("SessionStart", "s1"))
        store.apply(event("SessionEnd", "s1"))
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 50, costUSD: 1))
        #expect(store.sessions.isEmpty)
    }

    @Test func keepsTheLastKnownValuesAndIsntActivity() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        store.apply(event("UserPromptSubmit"), now: t0)
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 40, costUSD: 0.5))
        store.applyStatus(StatusUpdate(sessionId: "s1", costUSD: 0.75))
        let session = store.sessions["s1"]
        #expect(session?.contextPercent == 40)
        #expect(session?.costUSD == 0.75)
        #expect(session?.changedAt == t0 && session?.lastEventAt == t0)
        #expect(session?.state == .working)
    }

    @Test func sameValuesPublishNothing() {
        store.apply(event("UserPromptSubmit"))
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 40, costUSD: 0.5))
        var published = 0
        let subscription = store.$sessions.dropFirst().sink { _ in published += 1 }
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 40, costUSD: 0.5))
        #expect(published == 0)
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 41))
        #expect(published == 1)
        subscription.cancel()
    }

    @Test func survivesArchiving() throws {
        store.apply(event("UserPromptSubmit"))
        store.applyStatus(StatusUpdate(sessionId: "s1", contextPercent: 81, costUSD: 2))
        let data = try JSONEncoder().encode(Array(store.sessions.values))
        let saved = try JSONDecoder().decode([SessionStore.Session].self, from: data)
        #expect(saved.first?.contextPercent == 81 && saved.first?.costUSD == 2)
        // Sessions saved before this existed have neither.
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        object[0]["contextPercent"] = nil
        object[0]["costUSD"] = nil
        let old = try JSONDecoder().decode([SessionStore.Session].self, from: JSONSerialization.data(withJSONObject: object))
        #expect(old.first?.contextPercent == nil && old.first?.costUSD == nil)
    }

    @Test func inStateAndSessionsJSON() throws {
        store.apply(event("UserPromptSubmit", "a"))
        store.apply(event("UserPromptSubmit", "b"))
        store.applyStatus(StatusUpdate(sessionId: "a", contextPercent: 62.5, costUSD: 1.4))
        for data in [store.stateJSON(buddy: nil), store.summaryJSON()] {
            let state = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
            let sessions = try #require(state["sessions"] as? [[String: Any]])
            let a = try #require(sessions.first { $0["session_id"] as? String == "a" })
            let b = try #require(sessions.first { $0["session_id"] as? String == "b" })
            #expect(a["context_percent"] as? Double == 62.5)
            #expect(a["cost_usd"] as? Double == 1.4)
            #expect(b["context_percent"] is NSNull && b["cost_usd"] is NSNull)
        }
    }

    // MARK: What's shown

    func session(_ state: BuddyState, percent: Double?, cost: Double?) -> SessionStore.Session {
        var session = SessionStore.Session(id: "s", cwd: "/tmp/s", changedAt: Date(), lastEventAt: Date())
        session.state = state
        session.contextPercent = percent
        session.costUSD = cost
        return session
    }

    @Test func labels() {
        #expect(session(.working, percent: 62.4, cost: 1.4).usageLabel == "62% context · $1.40")
        #expect(session(.working, percent: nil, cost: 0.06).usageLabel == "$0.06")
        #expect(session(.working, percent: 8, cost: nil).usageLabel == "8% context")
        #expect(session(.working, percent: nil, cost: nil).usageLabel == nil)
        #expect(SessionStore.Session.dollars(140.4) == "$140")
    }

    @Test func gaugeFromEightyPercentAndGivesWayToWaiting() {
        #expect(UsageOverlay.info(for: session(.working, percent: 79.9, cost: nil), costCap: nil) == nil)
        #expect(UsageOverlay.info(for: session(.working, percent: 80, cost: nil), costCap: nil)?.contextPercent == 80)
        #expect(UsageOverlay.info(for: session(.idle, percent: 92, cost: nil), costCap: nil)?.contextPercent == 92)
        #expect(UsageOverlay.info(for: session(.finished, percent: 92, cost: nil), costCap: nil) == nil)
        #expect(UsageOverlay.info(for: session(.attention, percent: 92, cost: nil), costCap: nil) == nil)
        #expect(UsageOverlay.info(for: nil, costCap: 1) == nil)
    }

    @Test func costCap() {
        #expect(Settings.costCap(enabled: false, amount: 5) == nil)
        #expect(Settings.costCap(enabled: true, amount: 0) == nil)
        #expect(Settings.costCap(enabled: true, amount: 5) == 5)
        let over = session(.finished, percent: 95, cost: 5)
        #expect(over.isOverCostCap(5))
        #expect(!over.isOverCostCap(nil))
        #expect(!session(.working, percent: nil, cost: 4.99).isOverCostCap(5))
        #expect(!session(.working, percent: nil, cost: nil).isOverCostCap(5))
        // The coin stays while the buddy says "Done!"; the gauge doesn't.
        #expect(UsageOverlay.info(for: over, costCap: 5) == UsageOverlay.Info(contextPercent: nil, overCostCap: true))
    }

    @Test func bridgeRegistration() {
        let bridge = Data(#"{"statusLine":{"type":"command","command":"/Users/me/.claude-buddy/claude-buddy-statusline.sh","padding":2}}"#.utf8)
        let own = Data(#"{"statusLine":{"type":"command","command":"~/.claude/statusline.sh"}}"#.utf8)
        #expect(StatusLineBridge.registration(settings: bridge) == (true, true))
        #expect(StatusLineBridge.registration(settings: own) == (false, true))
        #expect(StatusLineBridge.registration(settings: Data("{}".utf8)) == (false, false))
        #expect(StatusLineBridge.registration(settings: nil) == (false, false))
        #expect(StatusLineBridge.registration(settings: Data("not json".utf8)) == (false, false))
    }
}
