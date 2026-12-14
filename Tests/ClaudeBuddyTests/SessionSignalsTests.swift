import Foundation
import Testing
@testable import ClaudeBuddy

/// `event(...)` plus the fields the hook derives: tool_use_id, error, limit_resets, todo counts.
private func signal(_ name: String, _ session: String = "s1", tool: String? = nil, id: String? = nil,
                    agent: String? = nil, notificationType: String? = nil, error: String? = nil,
                    resets: String? = nil, todo: (Int, Int)? = nil, source: String? = nil) -> HookEvent {
    var e = event(name, session, tool: tool, agent: agent, notificationType: notificationType, source: source)
    e.toolUseId = id
    e.error = error
    e.limitResets = resets
    e.todoDone = todo?.0
    e.todoTotal = todo?.1
    return e
}

private let t0 = Date(timeIntervalSince1970: 1_000_000)

@MainActor
struct SessionSignalsTests {
    let store = SessionStore()

    func apply(_ e: HookEvent, at seconds: TimeInterval = 0) {
        store.apply(e, now: t0.addingTimeInterval(seconds))
    }

    var s1: SessionStore.Session? { store.sessions["s1"] }

    // MARK: Decoding

    @Test func decodesTheDerivedFields() throws {
        let json = #"{"hook_event_name":"StopFailure","session_id":"s","error":"rate_limit","limit_resets":"3:45pm","#
            + #""tool_use_id":"toolu_01","todo_done":3,"todo_total":7}"#
        let e = try JSONDecoder().decode(HookEvent.self, from: Data(json.utf8))
        #expect(e.error == "rate_limit")
        #expect(e.limitResets == "3:45pm")
        #expect(e.toolUseId == "toolu_01")
        #expect(e.todoDone == 3 && e.todoTotal == 7)
        // An older hook sends none of them; jq sends null for a missing tool_use_id.
        let old = try JSONDecoder().decode(HookEvent.self, from: Data(#"{"hook_event_name":"Stop","session_id":"s","tool_use_id":null}"#.utf8))
        #expect(old.toolUseId == nil && old.error == nil && old.todoTotal == nil)
    }

    // MARK: Usage limits

    @Test func usageLimitRestsInsteadOfOops() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1"), at: 1)
        apply(signal("StopFailure", error: "rate_limit", resets: "3:45pm"), at: 2)
        #expect(s1?.state == .idle)
        #expect(s1?.isError == false)
        #expect(s1?.isLimited == true)
        #expect(s1?.agents.isEmpty == true)
        #expect(store.waitingCount == 0)
        #expect(s1?.limitTitle == "Limit · back at 3:45pm")
        #expect(s1?.statusLine() == "Limit · back at 3:45pm")
        #expect(s1?.changedAt == t0.addingTimeInterval(2))
    }

    @Test func otherErrorsStillSayOops() {
        apply(event("UserPromptSubmit"))
        apply(signal("StopFailure", error: "overloaded"), at: 1)
        #expect(s1?.state == .attention)
        #expect(s1?.isError == true)
        #expect(s1?.isLimited == false)
    }

    @Test func limitWithoutAResetTimeOrWithABadOne() {
        apply(signal("StopFailure", error: "rate_limit"))
        #expect(s1?.limitTitle == "Usage limit")
        apply(signal("StopFailure", error: "rate_limit", resets: "3pm; rm -rf"), at: 1)
        #expect(s1?.limit?.resets == nil)
    }

    @Test func limitRanksAboveIdleButBelowWorkAndWaiting() {
        apply(signal("StopFailure", "limited", error: "rate_limit", resets: "4pm"))
        apply(event("SessionStart", "fresh"), at: 5)
        #expect(store.top?.id == "limited")
        apply(event("UserPromptSubmit", "busy"), at: 6)
        #expect(store.top?.id == "busy")
        apply(event("Stop", "busy"), at: 7)
        #expect(store.top?.id == "busy")
        #expect(store.waitingCount == 1)
    }

    @Test func lateEventsFromTheTurnDontWakeALimitedSession() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 1)
        apply(signal("StopFailure", error: "rate_limit", resets: "3:45pm"), at: 2)
        apply(signal("PostToolUse", tool: "Bash", id: "t1"), at: 3)
        apply(event("SubagentStart", agent: "late"), at: 3)
        apply(event("Notification", notificationType: "idle_prompt"), at: 62)
        apply(event("Notification", notificationType: "quota_auto_resume_disabled"), at: 70)
        #expect(s1?.state == .idle)
        #expect(s1?.isLimited == true)
        #expect(s1?.agents.isEmpty == true)
        #expect(s1?.tools == nil)
    }

    @Test func limitLiftingContinuesTheTask() {
        apply(event("UserPromptSubmit"))
        apply(signal("StopFailure", error: "rate_limit", resets: "3:45pm"), at: 1)
        apply(event("Notification", notificationType: "quota_auto_resume_fired"), at: 600)
        #expect(s1?.state == .working)
        #expect(s1?.isLimited == false)
        #expect(s1?.turnStartedAt == t0.addingTimeInterval(600))
        // Informational as ever when nothing is limited.
        apply(event("Notification", notificationType: "quota_auto_resume_fired"), at: 601)
        #expect(s1?.state == .working)
    }

    @Test func aPromptOrAQuestionClearsTheLimit() {
        apply(signal("StopFailure", error: "rate_limit"))
        apply(event("UserPromptSubmit"), at: 1)
        #expect(s1?.state == .working)
        #expect(s1?.isLimited == false)

        apply(signal("StopFailure", error: "rate_limit"), at: 2)
        apply(event("Notification", notificationType: "quota_auto_resume_stale",
                    message: "Usage limit reset · press Enter to continue"), at: 3)
        #expect(s1?.state == .attention)
        #expect(s1?.isLimited == false)
    }

    @Test func resetTimesReadAsTheNextOccurrence() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        // t0 is Monday 1970-01-12 13:46:40 UTC.
        let limit = { (resets: String) in UsageLimit(resets: resets, since: t0).resetsAt(calendar: calendar) }
        let day = Date(timeIntervalSince1970: 11 * 86400)   // Monday 00:00 UTC
        #expect(limit("3:45pm") == day.addingTimeInterval(15 * 3600 + 45 * 60))
        #expect(limit("1pm") == day.addingTimeInterval(86400 + 13 * 3600))
        #expect(limit("12am") == day.addingTimeInterval(86400))
        #expect(limit("12:30pm") == day.addingTimeInterval(86400 + 12 * 3600 + 30 * 60))
        #expect(limit("Mon 12:00am") == day.addingTimeInterval(7 * 86400))
        #expect(limit("Wed 9am") == day.addingTimeInterval(2 * 86400 + 9 * 3600))
        #expect(limit("13pm") == nil)
        #expect(limit("Xyz 3pm") == nil)
        #expect(UsageLimit.validResets("Mon 12:00am") == "Mon 12:00am")
        #expect(UsageLimit.validResets("3:45pm\n") == nil)
    }

    @Test func limitLiftsAtItsResetTimeAndKeepsTheSessionUntilThen() throws {
        apply(signal("StopFailure", error: "rate_limit", resets: "Mon 12:00am"))
        let resetsAt = try #require(s1?.limit?.resetsAt())
        // Past the usual 3 quiet hours, but still waiting for the reset.
        store.removeStale(now: resetsAt.addingTimeInterval(-1))
        #expect(s1?.isLimited == true)
        store.removeStale(now: resetsAt)
        #expect(s1 == nil || s1?.isLimited == false)
    }

    // MARK: Running tools

    @Test func longToolIsNamedAfterThirtySeconds() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 10)
        let now = t0.addingTimeInterval(10 + 29)
        #expect(s1?.longTool(now: now) == nil)
        #expect(s1?.statusLine(now: now) == "Working · <1m")
        #expect(s1?.statusLine(now: t0.addingTimeInterval(10 + 6 * 60)) == "Running Bash · 6m")
        #expect(s1?.isToolLongRunning(now: t0.addingTimeInterval(10 + 5 * 60)) == true)
        apply(signal("PostToolUse", tool: "Bash", id: "t1"), at: 400)
        #expect(s1?.tools == nil)
        #expect(s1?.longTool(now: t0.addingTimeInterval(500)) == nil)
    }

    @Test func parallelToolsAndSubagentToolsAreKeptApart() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 1)
        apply(signal("PreToolUse", tool: "Read", id: "t2"), at: 2)
        apply(signal("PreToolUse", tool: "Grep", id: "t3", agent: "a1"), at: 0.5)
        #expect(s1?.currentTool?.name == "Bash")
        apply(signal("PostToolUse", tool: "Bash", id: "t1"), at: 3)
        #expect(s1?.currentTool?.name == "Read")
        apply(signal("PostToolUse", tool: "Read", id: "t2"), at: 4)
        // Only the subagent's tool is left: the main agent isn't running one.
        #expect(s1?.currentTool == nil)
        #expect(s1?.tools?.count == 1)
        apply(event("SubagentStop", agent: "a1"), at: 5)
        #expect(s1?.tools == nil)
    }

    @Test func toolsWithoutAnIdMatchByAgentAndName() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "Bash"), at: 1)
        #expect(s1?.currentTool?.name == "Bash")
        apply(signal("PostToolUseFailure", tool: "Bash"), at: 2)
        #expect(s1?.tools == nil)
    }

    @Test func turnEndClearsTools() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 1)
        apply(event("Stop"), at: 2)
        #expect(s1?.tools == nil)
        // A late PreToolUse after Stop isn't tracked.
        apply(signal("PreToolUse", tool: "Bash", id: "t2"), at: 3)
        #expect(s1?.tools == nil)
        #expect(s1?.state == .finished)
    }

    // PreToolUse fires before PermissionRequest, but they're posted in the background and can arrive
    // in either order: the prompt, its approval and the tool clock must all work both ways.
    @Test(arguments: [false, true])
    func permissionPromptWithPreToolUseInEitherOrder(_ promptFirst: Bool) {
        apply(event("UserPromptSubmit"))
        if promptFirst {
            apply(event("PermissionRequest", tool: "Bash"), at: 1)
            apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 1)
        } else {
            apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 1)
            apply(event("PermissionRequest", tool: "Bash"), at: 1)
        }
        #expect(s1?.state == .attention)
        #expect(s1?.isPermissionPrompt == true)
        #expect(s1?.statusLine(now: t0.addingTimeInterval(120)) == "Needs you · Bash")
        #expect(s1?.tools?.count == 1)
        apply(signal("PostToolUse", tool: "Bash", id: "t1"), at: 60)
        #expect(s1?.state == .working)
        #expect(s1?.tools == nil)
    }

    @Test func deniedPromptForgetsItsTool() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "Bash", id: "t1"), at: 1)
        apply(event("PermissionRequest", tool: "Bash"), at: 1)
        apply(event("Notification", notificationType: "idle_prompt"), at: 70)
        #expect(s1?.state == .idle)
        #expect(s1?.tools == nil)
    }

    @Test func mcpToolsAreNamedShort() {
        apply(event("UserPromptSubmit"))
        apply(signal("PreToolUse", tool: "mcp__github__create_issue", id: "t1"))
        #expect(s1?.longTool(now: t0.addingTimeInterval(60))?.name == "create_issue")
    }

    // MARK: Todos

    @Test func todoProgressComesFromTodoWrite() {
        apply(event("UserPromptSubmit"))
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (3, 7)), at: 1)
        #expect(s1?.todo == TodoProgress(done: 3, total: 7))
        // A subagent's own list doesn't replace the session's.
        apply(signal("PostToolUse", tool: "TodoWrite", agent: "a1", todo: (0, 2)), at: 2)
        #expect(s1?.todo == TodoProgress(done: 3, total: 7))
        // Odd counts are clamped; an empty list clears it.
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (9, 7)), at: 3)
        #expect(s1?.todo == TodoProgress(done: 7, total: 7))
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (0, 0)), at: 4)
        #expect(s1?.todo == nil)
    }

    @Test func finishedTodoListGoesWithTheNextTurn() {
        apply(event("UserPromptSubmit"))
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (2, 4)), at: 1)
        apply(event("Stop"), at: 2)
        #expect(s1?.todo == TodoProgress(done: 2, total: 4))
        apply(event("UserPromptSubmit"), at: 3)
        #expect(s1?.todo == TodoProgress(done: 2, total: 4))
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (4, 4)), at: 4)
        apply(event("Stop"), at: 5)
        apply(event("UserPromptSubmit"), at: 6)
        #expect(s1?.todo == nil)
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (1, 3)), at: 7)
        apply(event("SessionStart", source: "clear"), at: 8)
        #expect(s1?.todo == nil)
    }

    // MARK: JSON

    @Test func stateJSONHasTheSignals() throws {
        apply(signal("StopFailure", "limited", error: "rate_limit", resets: "3:45pm"))
        apply(event("UserPromptSubmit", "busy"), at: 1)
        apply(signal("PostToolUse", "busy", tool: "TodoWrite", todo: (1, 2)), at: 2)
        let state = try #require(JSONSerialization.jsonObject(with: store.stateJSON(buddy: nil)) as? [String: Any])
        #expect(state["limited"] as? Bool == false)
        let sessions = try #require(state["sessions"] as? [[String: Any]])
        let limited = try #require(sessions.first { $0["session_id"] as? String == "limited" })
        #expect(limited["limited"] as? Bool == true)
        #expect(limited["limit_resets"] as? String == "3:45pm")
        let busy = try #require(sessions.first { $0["session_id"] as? String == "busy" })
        #expect(busy["todo_done"] as? Int == 1 && busy["todo_total"] as? Int == 2)
        #expect(busy["limit_resets"] is NSNull)

        let summary = try #require(JSONSerialization.jsonObject(with: store.summaryJSON()) as? [String: Any])
        let list = try #require(summary["sessions"] as? [[String: Any]])
        #expect(list.contains { $0["limit_resets"] as? String == "3:45pm" })
    }

    @Test func archiveRoundTripsTheSignals() throws {
        apply(event("UserPromptSubmit"))
        apply(signal("PostToolUse", tool: "TodoWrite", todo: (1, 3)), at: 1)
        apply(signal("StopFailure", error: "rate_limit", resets: "3pm"), at: 2)
        let data = try JSONEncoder().encode(Array(store.sessions.values))
        let saved = try JSONDecoder().decode([SessionStore.Session].self, from: data)
        #expect(saved.first?.limit?.resets == "3pm")
        #expect(saved.first?.todo == TodoProgress(done: 1, total: 3))
    }
}
