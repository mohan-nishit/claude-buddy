import Foundation
import Testing
@testable import ClaudeBuddy

/// A hook payload with only the fields a test cares about.
func event(_ name: String, _ session: String = "s1", tool: String? = nil, agent: String? = nil,
           agentType: String? = nil, notificationType: String? = nil, message: String? = nil,
           source: String? = nil, cwd: String? = nil, branch: String? = nil) -> HookEvent {
    HookEvent(hookEventName: name, sessionId: session, cwd: cwd ?? "/tmp/\(session)", notificationType: notificationType,
              message: message, toolName: tool, agentId: agent, agentType: agentType, source: source, gitBranch: branch)
}

/// Every test runs on a fixed clock so the time-based rules are deterministic.
private let t0 = Date(timeIntervalSince1970: 1_000_000)

@MainActor
struct SessionStoreTests {
    let store = SessionStore()

    func apply(_ e: HookEvent, at seconds: TimeInterval = 0) {
        store.apply(e, now: t0.addingTimeInterval(seconds))
    }

    func state(_ id: String = "s1") -> BuddyState? { store.sessions[id]?.state }

    // MARK: Ordering

    @Test func postToolUseAfterStopDoesNotOverrideFinished() {
        apply(event("UserPromptSubmit"))
        apply(event("Stop"), at: 1)
        apply(event("PostToolUse", tool: "Bash"), at: 2)
        #expect(state() == .finished)
    }

    @Test func postToolUseResumesWorkAfterAnsweredPermission() {
        apply(event("UserPromptSubmit"))
        apply(event("PermissionRequest", tool: "Bash"), at: 1)
        #expect(state() == .attention)
        // Another parallel tool finishing doesn't mean the prompt was answered.
        apply(event("PostToolUse", tool: "Read"), at: 2)
        #expect(state() == .attention)
        apply(event("PostToolUse", tool: "Bash"), at: 3)
        #expect(state() == .working)
    }

    @Test func postToolUseDoesNotClearStopFailure() {
        apply(event("UserPromptSubmit"))
        apply(event("StopFailure"), at: 1)
        apply(event("PostToolUse"), at: 2)
        #expect(state() == .attention)
        #expect(store.sessions["s1"]?.isError == true)
    }

    @Test func firstSightMidTurnShowsWorking() {
        apply(event("PostToolUse", tool: "Bash"))
        #expect(state() == .working)
    }

    @Test func idlePromptOnlyEscalatesUnansweredDone() {
        apply(event("UserPromptSubmit"))
        apply(event("Notification", notificationType: "idle_prompt"), at: 1)
        #expect(state() == .working)
        apply(event("Stop"), at: 2)
        apply(event("Notification", notificationType: "idle_prompt"), at: 60)
        #expect(state() == .attention)
    }

    // MARK: SessionEnd

    @Test func stragglersAfterSessionEndAreIgnored() {
        apply(event("UserPromptSubmit"))
        apply(event("SessionEnd"), at: 1)
        #expect(store.sessions["s1"] == nil)
        apply(event("PostToolUse"), at: 2)
        apply(event("Stop"), at: 3)
        #expect(store.sessions["s1"] == nil)
    }

    @Test func sessionStartRevivesEndedSession() {
        apply(event("UserPromptSubmit"))
        apply(event("SessionEnd"), at: 1)
        apply(event("SessionStart"), at: 2)
        #expect(state() == .idle)
        apply(event("UserPromptSubmit"), at: 3)
        #expect(state() == .working)
    }

    @Test func endedSessionIsForgottenAfterAMinute() {
        apply(event("SessionEnd"))
        apply(event("UserPromptSubmit"), at: 61)
        #expect(state() == .working)
    }

    // MARK: Subagents

    @Test func duplicateSubagentStartCountsOnce() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1", agentType: "Explore"), at: 1)
        apply(event("SubagentStart", agent: "a1", agentType: "Explore"), at: 2)
        #expect(store.sessions["s1"]?.agents.count == 1)
        #expect(store.sessions["s1"]?.agents["a1"]?.startedAt == t0.addingTimeInterval(1))
    }

    @Test func unknownSubagentStopIsHarmless() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1"), at: 1)
        apply(event("SubagentStop", agent: "internal"), at: 2)
        #expect(store.sessions["s1"]?.agents.keys.sorted() == ["a1"])
        apply(event("SubagentStop", agent: "a1"), at: 3)
        apply(event("SubagentStop", agent: "a1"), at: 4)
        #expect(store.sessions["s1"]?.agents.isEmpty == true)
    }

    @Test func subagentStopUnderANewSessionIdStopsItWhereItStarted() {
        // The conversation restarts mid-turn and carries on as "new"; its agents started under "old".
        apply(event("UserPromptSubmit", "old"))
        apply(event("SubagentStart", "old", agent: "a1"), at: 1)
        apply(event("SubagentStart", "old", agent: "a2"), at: 1)
        apply(event("UserPromptSubmit", "new"), at: 2)
        // A hook fired inside a2 under the new id keeps it alive where it started.
        apply(event("PostToolUse", "new", agent: "a2"), at: 20 * 60)
        apply(event("SubagentStop", "new", agent: "a1"), at: 20 * 60)
        #expect(store.sessions["old"]?.agents.keys.sorted() == ["a2"])
        #expect(store.sessions["new"]?.agents.isEmpty == true)
        store.removeStale(now: t0.addingTimeInterval(30 * 60 + 1))
        #expect(store.sessions["old"]?.agents.keys.sorted() == ["a2"])
        apply(event("SubagentStop", "new", agent: "a2"), at: 31 * 60)
        #expect(store.sessions["old"]?.agents.isEmpty == true)
    }

    @Test func subagentEventsDontMoveTheSessionsFolder() {
        apply(event("UserPromptSubmit", cwd: "/code/shop", branch: "main"))
        apply(event("SubagentStart", agent: "a1", cwd: "/code/shop/.claude/worktrees/agent-a1", branch: "worktree-agent-a1"), at: 1)
        apply(event("PostToolUse", tool: "Bash", agent: "a1", cwd: "/code/shop/.claude/worktrees/agent-a1",
                    branch: "worktree-agent-a1"), at: 2)
        #expect(store.sessions["s1"]?.cwd == "/code/shop")
        #expect(store.sessions["s1"]?.branch == "main")
        // A session first heard of through a subagent is named by it until the main agent speaks.
        apply(event("PostToolUse", "s2", tool: "Read", agent: "b1", cwd: "/code/web/wt", branch: "wt"), at: 3)
        #expect(store.sessions["s2"]?.cwd == "/code/web/wt")
        apply(event("PostToolUse", "s2", tool: "Read", cwd: "/code/web", branch: "main"), at: 4)
        #expect(store.sessions["s2"]?.cwd == "/code/web")
        #expect(store.sessions["s2"]?.branch == "main")
    }

    @Test func agentsClearedWhenTurnFails() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1"), at: 1)
        apply(event("SubagentStart", agent: "a2"), at: 2)
        apply(event("StopFailure"), at: 3)
        #expect(store.sessions["s1"]?.agents.isEmpty == true)
    }

    // The turn waits for its foreground subagents, so the ones still running at Stop are background ones.
    @Test func agentsOutlivingTheTurnRunInTheBackground() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "fg"), at: 1)
        apply(event("SubagentStart", agent: "bg"), at: 2)
        apply(event("SubagentStop", agent: "fg"), at: 3)
        #expect(store.runningAgents == [.init(key: "s1/bg", isBackground: false)])
        apply(event("Stop"), at: 4)
        #expect(state() == .finished)
        #expect(store.runningAgents == [.init(key: "s1/bg", isBackground: true)])
        #expect(store.backgroundCount == 1)
        #expect(store.sessions["s1"]?.statusLine() == "Done · 1 in background")

        // A late start belongs to the turn that just ended.
        apply(event("SubagentStart", agent: "late"), at: 5)
        #expect(store.sessions["s1"]?.agents.keys.sorted() == ["bg"])

        // Still out after "Done!" is acknowledged, and through the next turn.
        store.acknowledge("s1")
        #expect(store.runningAgents.map(\.key) == ["s1/bg"])
        apply(event("UserPromptSubmit"), at: 6)
        apply(event("SubagentStart", agent: "next"), at: 7)
        // The turn's own agent comes first, nearest the buddy.
        #expect(store.runningAgents == [.init(key: "s1/next", isBackground: false), .init(key: "s1/bg", isBackground: true)])

        apply(event("SubagentStop", agent: "bg"), at: 8)
        #expect(store.runningAgents == [.init(key: "s1/next", isBackground: false)])
        #expect(store.backgroundCount == 0)
    }

    @Test func backgroundAgentsShowWhateverTheBuddyShows() {
        apply(event("UserPromptSubmit", "x"))
        apply(event("SubagentStart", "x", agent: "bg"), at: 1)
        apply(event("Stop", "x"), at: 2)
        apply(event("UserPromptSubmit", "y"))
        apply(event("SubagentStart", "y", agent: "fg"), at: 3)
        apply(event("PermissionRequest", "y", tool: "Bash"), at: 4)
        // "Need you!" hides y's foreground agent, not x's background one.
        #expect(store.runningAgents == [.init(key: "x/bg", isBackground: true)])
        store.snooze("x", now: t0)
        #expect(store.runningAgents.isEmpty)
    }

    @Test func backgroundAgentsClearedOnResume() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "bg"), at: 1)
        apply(event("Stop"), at: 2)
        apply(event("SessionStart", source: "resume"), at: 10)
        #expect(store.sessions["s1"]?.agents.isEmpty == true)
    }

    @Test func agentsClearedOnSessionEnd() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1"), at: 1)
        apply(event("SessionEnd"), at: 2)
        apply(event("SessionStart"), at: 3)
        #expect(store.sessions["s1"]?.agents.isEmpty == true)
    }

    @Test func subagentExpiresAfterThirtyQuietMinutes() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1"), at: 0)
        apply(event("SubagentStart", agent: "a2"), at: 0)
        // A hook fired inside a1 keeps it alive.
        apply(event("PostToolUse", agent: "a1"), at: 20 * 60)
        store.removeStale(now: t0.addingTimeInterval(30 * 60 - 1))
        #expect(store.sessions["s1"]?.agents.count == 2)
        store.removeStale(now: t0.addingTimeInterval(30 * 60))
        #expect(store.sessions["s1"]?.agents.keys.sorted() == ["a1"])
        store.removeStale(now: t0.addingTimeInterval(50 * 60))
        #expect(store.sessions["s1"]?.agents.isEmpty == true)
        #expect(store.sessions["s1"] != nil)
    }

    @Test func sessionGoesStaleAfterThreeHours() {
        apply(event("UserPromptSubmit", "old"))
        apply(event("UserPromptSubmit", "new"), at: 60 * 60)
        store.removeStale(now: t0.addingTimeInterval(3 * 60 * 60 - 1))
        #expect(store.sessions.count == 2)
        store.removeStale(now: t0.addingTimeInterval(3 * 60 * 60))
        #expect(store.sessions.keys.sorted() == ["new"])
    }

    // MARK: Derived state

    @Test func topPrefersUrgencyThenRecency() {
        #expect(store.top == nil)
        apply(event("UserPromptSubmit", "working"))
        apply(event("UserPromptSubmit", "done"), at: 1)
        apply(event("Stop", "done"), at: 2)
        #expect(store.top?.id == "done")
        apply(event("UserPromptSubmit", "asks"), at: 3)
        apply(event("PermissionRequest", "asks"), at: 4)
        #expect(store.top?.id == "asks")
        // Two sessions in the same state: the most recent change wins.
        apply(event("UserPromptSubmit", "done2"), at: 5)
        apply(event("Stop", "done2"), at: 6)
        store.acknowledge("asks")
        #expect(store.top?.id == "done2")
    }

    @Test func waitingCountCountsFinishedAndAttention() {
        apply(event("UserPromptSubmit", "a"))
        apply(event("UserPromptSubmit", "b"))
        apply(event("Stop", "b"), at: 1)
        apply(event("UserPromptSubmit", "c"))
        apply(event("Notification", "c"), at: 1)
        apply(event("SessionStart", "d"))
        #expect(store.waitingCount == 2)
        store.acknowledgeAll()
        #expect(store.waitingCount == 0)
    }

    @Test func runningAgentsOnlyWhileBuddyShowsWorking() {
        apply(event("UserPromptSubmit", "x"))
        apply(event("SubagentStart", "x", agent: "late"), at: 2)
        apply(event("UserPromptSubmit", "y"))
        apply(event("SubagentStart", "y", agent: "early"), at: 1)
        #expect(store.runningAgents.map(\.key) == ["y/early", "x/late"])

        // Another session finishing takes over the buddy, so the minis go away...
        apply(event("UserPromptSubmit", "z"))
        apply(event("Stop", "z"), at: 3)
        #expect(store.runningAgents.isEmpty)
        // ...and come back once that "Done!" is acknowledged.
        store.acknowledge("z")
        #expect(store.runningAgents.map(\.key) == ["y/early", "x/late"])
    }

    @Test func subagentStartWakesIdleSession() {
        apply(event("SessionStart"))
        apply(event("SubagentStart", agent: "a1"), at: 1)
        #expect(state() == .working)
        #expect(store.runningAgents.map(\.key) == ["s1/a1"])
    }

    // Alerts (System/Alerts.swift) sound for a state the session newly reaches, so a repeated
    // event mustn't count as a new one.
    @Test func repeatedEventsDontChangeTheState() {
        apply(event("UserPromptSubmit"))
        apply(event("Stop"), at: 1)
        apply(event("Stop"), at: 2)
        #expect(state() == .finished)
        #expect(store.sessions["s1"]?.changedAt == t0.addingTimeInterval(1))
        apply(event("Notification", notificationType: "idle_prompt"), at: 60)
        #expect(state() == .attention)
    }

    // MARK: Persistence

    @Test func restoreRoundTripsAndDropsWhatWentStale() throws {
        apply(event("UserPromptSubmit", "live"))
        apply(event("SubagentStart", "live", agent: "a1"))
        apply(event("UserPromptSubmit", "old"))
        let sessions = store.sessions.values.map { session in
            var session = session
            if session.id == "live" { session.terminal = TerminalInfo(itermSessionId: "ABC-123") }
            return session
        }
        let data = try JSONEncoder().encode(sessions)
        let saved = try JSONDecoder().decode([SessionStore.Session].self, from: data)

        // Relaunch 40 minutes later: the subagent has expired, but the session itself hasn't.
        let restored = SessionStore()
        restored.restore(saved, now: t0.addingTimeInterval(40 * 60))
        #expect(restored.sessions["live"]?.state == .working)
        #expect(restored.sessions["live"]?.terminal?.itermSessionId == "ABC-123")
        #expect(restored.sessions["live"]?.agents.isEmpty == true)

        // Relaunch after 3 hours: both sessions are gone.
        let late = SessionStore()
        late.restore(saved, now: t0.addingTimeInterval(3 * 60 * 60))
        #expect(late.sessions.isEmpty)
    }

    // MARK: What it's waiting for

    @Test func keepsTheToolAndTheNotificationMessage() {
        apply(event("UserPromptSubmit"))
        apply(event("PermissionRequest", tool: "Bash"), at: 1)
        apply(event("Notification", notificationType: "permission_prompt",
                    message: "Claude needs your permission to use Bash"), at: 7)
        #expect(store.sessions["s1"]?.toolLabel == "Bash")
        #expect(store.sessions["s1"]?.waitingMessage == "Claude needs your permission to use Bash")
        #expect(store.sessions["s1"]?.statusLine() == "Needs you · Claude needs your permission to use Bash")
        apply(event("PostToolUse", tool: "Bash"), at: 8)
        #expect(store.sessions["s1"]?.pendingTool == nil)
        #expect(store.sessions["s1"]?.waitingMessage == nil)
    }

    @Test func messageIsOneShortLineOfPlainText() {
        #expect(SessionStore.sanitized("  Claude\nneeds\u{202E} you\t\u{07} ") == "Claude needs you")
        #expect(SessionStore.sanitized(" \n\u{0} ") == nil)
        let long = SessionStore.sanitized(String(repeating: "a", count: 200))
        #expect(long?.count == SessionStore.maxMessageLength)
        #expect(long?.hasSuffix("…") == true)
    }

    @Test func mcpToolsAreShownByTheirOwnName() {
        apply(event("PermissionRequest", tool: "mcp__github__create_issue"))
        #expect(store.sessions["s1"]?.toolLabel == "create_issue")
    }

    @Test func informationalNotificationsDontNeedYou() {
        apply(event("UserPromptSubmit"))
        apply(event("Notification", notificationType: "auth_success", message: "Logged in"), at: 1)
        #expect(state() == .working)
    }

    // MARK: Turn duration

    @Test func turnClockRunsThroughPermissionPromptsAndStopsWithTheTurn() {
        apply(event("UserPromptSubmit"))
        apply(event("PermissionRequest", tool: "Bash"), at: 60)
        apply(event("PostToolUse", tool: "Bash"), at: 120)
        // A prompt queued mid-turn doesn't restart the clock.
        apply(event("UserPromptSubmit"), at: 180)
        let session = store.sessions["s1"]!
        #expect(session.turnStartedAt == t0)
        #expect(abs((session.workingFor(now: t0.addingTimeInterval(9 * 60)) ?? 0) - 9 * 60) < 0.001)
        #expect(!session.isLongRunning(now: t0.addingTimeInterval(10 * 60 - 1)))
        #expect(session.isLongRunning(now: t0.addingTimeInterval(10 * 60)))
        #expect(session.statusLine(now: t0.addingTimeInterval(12 * 60)) == "Working · 12m")
        apply(event("Stop"), at: 700)
        #expect(store.sessions["s1"]?.turnStartedAt == nil)
        apply(event("UserPromptSubmit"), at: 800)
        #expect(store.sessions["s1"]?.turnStartedAt == t0.addingTimeInterval(800))
    }

    @Test func promptAfterADeniedPermissionStartsANewTurn() {
        apply(event("UserPromptSubmit"))
        apply(event("PermissionRequest", tool: "Bash"), at: 60)
        apply(event("UserPromptSubmit"), at: 90)
        #expect(state() == .working)
        #expect(store.sessions["s1"]?.turnStartedAt == t0.addingTimeInterval(90))
    }

    @Test func durationsReadShort() {
        typealias S = SessionStore.Session
        #expect(S.duration(30) == "<1m")
        #expect(S.duration(12 * 60 + 5) == "12m")
        #expect(S.duration(65 * 60) == "1h 05m")
    }

    // MARK: Names

    @Test func branchIsValidatedAndShownWithTheProject() {
        apply(event("SessionStart", cwd: "/code/shop", branch: "feature/login"))
        #expect(store.sessions["s1"]?.baseName == "shop · feature/login")
        apply(event("UserPromptSubmit", cwd: "/code/shop", branch: "bad branch\"; rm"), at: 1)
        #expect(store.sessions["s1"]?.branch == nil)
        #expect(SessionStore.validBranch("-x") == nil)
        let long = SessionStore.shortened(String(repeating: "b", count: 100), to: SessionStore.maxBranchLength)
        #expect(long.count == SessionStore.maxBranchLength)
    }

    @Test func sessionsThatWouldLookAlikeAreToldApart() {
        apply(event("SessionStart", "a", cwd: "/code/shop", branch: "main"))
        apply(event("SessionStart", "b", cwd: "/code/shop", branch: "main"))
        apply(event("SessionStart", "c", cwd: "/code/shop", branch: "fix"))
        apply(event("SessionStart", "d", cwd: "/old/shop", branch: "fix"))
        apply(event("SessionStart", "e", cwd: "/code/api"))
        #expect(store.displayNames == [
            "a": "shop · main (1)", "b": "shop · main (2)",
            "c": "code/shop · fix", "d": "old/shop · fix",
            "e": "api",
        ])
    }

    // MARK: Compaction and resume

    @Test func compactingShowsUntilTheNextEvent() {
        apply(event("UserPromptSubmit"))
        let before = store.displayKey
        apply(event("PreCompact"), at: 1)
        #expect(store.sessions["s1"]?.isCompacting == true)
        #expect(store.sessions["s1"]?.statusLine() == "Compacting…")
        #expect(store.displayKey != before)
        #expect(state() == .working)
        apply(event("PostCompact"), at: 20)
        #expect(store.sessions["s1"]?.isCompacting == false)
    }

    @Test func lostCompactionEndExpires() {
        apply(event("PreCompact"))
        store.removeStale(now: t0.addingTimeInterval(10 * 60))
        #expect(store.sessions["s1"]?.isCompacting == false)
    }

    @Test func resumeClearsAStaleState() {
        apply(event("UserPromptSubmit"))
        apply(event("Stop"), at: 1)
        apply(event("SessionStart", source: "resume"), at: 600)
        #expect(state() == .idle)
        // Left working by a claude that was killed mid-turn.
        apply(event("UserPromptSubmit", "k"))
        apply(event("SessionStart", "k", source: "resume"), at: 600)
        #expect(state("k") == .idle)
        // ...but a prompt that overtook the resume's SessionStart keeps working.
        apply(event("UserPromptSubmit", "r"), at: 700)
        apply(event("SessionStart", "r", source: "resume"), at: 701)
        #expect(state("r") == .working)
        // A SessionStart after compaction is mid-turn.
        apply(event("SessionStart", "r", source: "compact"), at: 800)
        #expect(state("r") == .working)
    }

    // MARK: Denied and failed permission prompts

    @Test func approvedToolThatFailsResumesWork() {
        apply(event("UserPromptSubmit"))
        apply(event("PermissionRequest", tool: "Bash"), at: 1)
        apply(event("PostToolUseFailure", tool: "Bash"), at: 5)
        #expect(state() == .working)
    }

    @Test func idlePromptAfterAPermissionPromptMeansItWasDenied() {
        apply(event("UserPromptSubmit"))
        apply(event("PermissionRequest", tool: "Bash"), at: 1)
        apply(event("Notification", notificationType: "idle_prompt"), at: 70)
        #expect(state() == .idle)
        #expect(store.waitingCount == 0)
    }

    @Test func subagentToolsDontAnswerTheMainAgentsPrompt() {
        apply(event("UserPromptSubmit"))
        apply(event("SubagentStart", agent: "a1"), at: 1)
        apply(event("PermissionRequest", tool: "Bash"), at: 2)
        apply(event("PostToolUse", tool: "Bash", agent: "a1"), at: 3)
        #expect(state() == .attention)
        apply(event("PostToolUse", tool: "Bash"), at: 4)
        #expect(state() == .working)
        // And the other way round: a subagent's prompt is answered by its own tool.
        apply(event("PermissionRequest", tool: "Edit", agent: "a1"), at: 5)
        apply(event("PostToolUse", tool: "Edit"), at: 6)
        #expect(state() == .attention)
        apply(event("PostToolUse", tool: "Edit", agent: "a1"), at: 7)
        #expect(state() == .working)
    }

    // MARK: Snooze

    @Test func snoozedSessionDoesntDriveTheBuddy() {
        apply(event("UserPromptSubmit", "quiet"))
        apply(event("SubagentStart", "quiet", agent: "a1"))
        apply(event("UserPromptSubmit", "busy"))
        store.snooze("quiet", now: t0)
        #expect(store.runningAgents.isEmpty)
        apply(event("PermissionRequest", "quiet", tool: "Bash"), at: 1)
        #expect(store.top?.id == "busy")
        #expect(store.waitingCount == 0)
        #expect(store.sortedSessions.last?.id == "quiet")

        store.expireSnoozes(now: t0.addingTimeInterval(30 * 60 - 1))
        #expect(store.sessions["quiet"]?.isSnoozed == true)
        store.expireSnoozes(now: t0.addingTimeInterval(30 * 60))
        #expect(store.top?.id == "quiet")
        #expect(store.waitingCount == 1)
    }

    @Test func unsnoozeAndEverythingSnoozed() {
        apply(event("UserPromptSubmit"))
        apply(event("Stop"), at: 1)
        store.snooze("s1", now: t0)
        #expect(store.top == nil)
        #expect(store.displayKey == "none")
        store.unsnooze("s1")
        #expect(store.top?.id == "s1")
    }

    @Test func snoozeSurvivesARelaunchUntilItRunsOut() throws {
        apply(event("UserPromptSubmit"))
        store.snooze("s1", now: t0)
        let data = try JSONEncoder().encode(Array(store.sessions.values))
        let saved = try JSONDecoder().decode([SessionStore.Session].self, from: data)
        let restored = SessionStore()
        restored.restore(saved, now: t0.addingTimeInterval(10 * 60))
        #expect(restored.sessions["s1"]?.snoozedUntil == t0.addingTimeInterval(30 * 60))
        let later = SessionStore()
        later.restore(saved, now: t0.addingTimeInterval(31 * 60))
        #expect(later.sessions["s1"]?.isSnoozed == false)
    }

    @Test func archiveFromBeforeTheNewFieldsStillLoads() throws {
        let json = #"[{"id":"s1","cwd":"/tmp/s1","state":1,"isError":false,"resumeState":0,"#
            + #""changedAt":0,"lastEventAt":0,"agents":{}}]"#
        let sessions = try JSONDecoder().decode([SessionStore.Session].self, from: Data(json.utf8))
        #expect(sessions.first?.state == .working)
        #expect(sessions.first?.branch == nil)
        #expect(sessions.first?.snoozedUntil == nil)
    }
}
