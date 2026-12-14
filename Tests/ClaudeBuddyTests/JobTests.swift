import Foundation
import Testing
@testable import ClaudeBuddy

/// A buddy-run event for job `id`, as the hook sends it.
private func job(_ name: String, _ id: String = "job-1", command: String? = "make test", exitCode: Int? = nil,
                 cwd: String = "/code/api") -> HookEvent {
    HookEvent(hookEventName: name, sessionId: id, cwd: cwd, notificationType: nil, message: nil, toolName: nil,
              agentId: nil, agentType: nil, kind: "job", command: command, exitCode: exitCode)
}

private let t0 = Date(timeIntervalSince1970: 1_000_000)

@MainActor
struct JobTests {
    let store = SessionStore()

    func apply(_ e: HookEvent, at seconds: TimeInterval = 0) {
        store.apply(e, now: t0.addingTimeInterval(seconds))
    }

    var session: SessionStore.Session? { store.sessions["job-1"] }

    @Test func runsThenFinishes() {
        apply(job("UserPromptSubmit"))
        #expect(session?.state == .working)
        #expect(session?.job == SessionStore.Job(command: "make test"))
        #expect(session?.jobStatusLine(now: t0.addingTimeInterval(125)) == "Working · 2m")
        apply(job("Stop", exitCode: 0), at: 130)
        #expect(session?.state == .finished)
        #expect(session?.isError == false)
        #expect(session?.job?.exitCode == 0)
        #expect(session?.statusLine() == "Done")
    }

    @Test func failureShowsOopsWithTheExitCode() {
        apply(job("UserPromptSubmit"))
        apply(job("StopFailure", exitCode: 2), at: 5)
        #expect(session?.state == .attention)
        #expect(session?.isError == true)
        #expect(session?.statusLine() == "Failed · exit 2")
        #expect(store.top?.id == "job-1")
    }

    @Test func namedByCommandAndProject() {
        apply(job("UserPromptSubmit"))
        #expect(session.map(store.name(of:)) == "make test · api")
    }

    @Test func commandIsSanitizedAndShortened() {
        apply(job("UserPromptSubmit", command: "make\n\u{1B}[31mtest\t" + String(repeating: "x", count: 60)))
        let command = session?.job?.command ?? ""
        #expect(!command.contains("\n") && !command.contains("\u{1B}") && !command.contains("\t"))
        #expect(command.count == SessionStore.maxCommandLength)
        apply(job("UserPromptSubmit", "job-2", command: " \n "))
        #expect(store.sessions["job-2"]?.job?.command == "job")
    }

    @Test func startArrivingAfterTheEndIsIgnored() {
        // The hook posts in the background, so the end can overtake the start (or a heartbeat).
        apply(job("Stop", exitCode: 0))
        apply(job("UserPromptSubmit"), at: 0.1)
        #expect(session?.state == .finished)
        apply(job("StopFailure", "job-2", exitCode: 1))
        apply(job("UserPromptSubmit", "job-2"), at: 0.1)
        #expect(store.sessions["job-2"]?.isError == true)
    }

    @Test func heartbeatKeepsItWorking() {
        apply(job("UserPromptSubmit"))
        apply(job("UserPromptSubmit"), at: 300)
        #expect(session?.state == .working)
        #expect(session?.turnStartedAt == t0)
        store.removeStale(now: t0.addingTimeInterval(300 + SessionStore.jobStaleAfter - 1))
        #expect(session != nil)
    }

    @Test func lostJobIsDropped() {
        // buddy-run killed outright: no end, and no more heartbeats.
        apply(job("UserPromptSubmit"))
        store.removeStale(now: t0.addingTimeInterval(SessionStore.jobStaleAfter))
        #expect(session == nil)
    }

    @Test func finishedJobStaysUntilSeen() {
        apply(job("UserPromptSubmit"))
        apply(job("Stop", exitCode: 0), at: 10)
        store.removeStale(now: t0.addingTimeInterval(10 + SessionStore.jobStaleAfter + 60))
        #expect(session?.state == .finished)
        store.acknowledge("job-1")
        #expect(session == nil)
    }

    @Test func seenFailureGoesToo() {
        apply(job("StopFailure", exitCode: 1))
        store.acknowledge("job-1")
        #expect(session == nil)
        #expect(store.waitingCount == 0)
    }

    @Test func workingJobIsNotRemovedWhenClicked() {
        apply(job("UserPromptSubmit"))
        store.acknowledge("job-1")
        #expect(session?.state == .working)
    }

    @Test func interruptedJobGoes() {
        apply(job("UserPromptSubmit"))
        apply(job("SessionEnd"), at: 5)
        #expect(session == nil)
        apply(job("UserPromptSubmit"), at: 5.1)   // a heartbeat already on its way
        #expect(session == nil)
    }

    @Test func sessionsAreNotJobs() {
        store.apply(event("UserPromptSubmit"))
        #expect(store.sessions["s1"]?.job == nil)
        // A job's fields on an event without "kind":"job" are ignored.
        var e = event("Stop")
        e.command = "rm -rf"
        e.exitCode = 1
        store.apply(e)
        #expect(store.sessions["s1"]?.job == nil)
        #expect(store.sessions["s1"]?.state == .finished)
    }

    @Test func decodesFromTheHookJSON() throws {
        let json = #"{"hook_event_name":"StopFailure","session_id":"job-1","cwd":"/code/api","kind":"job","command":"make test","exit_code":2}"#
        let e = try JSONDecoder().decode(HookEvent.self, from: Data(json.utf8))
        #expect(e.kind == "job" && e.command == "make test" && e.exitCode == 2)
    }

    @Test func stateAndSessionsSayWhichAreJobs() throws {
        apply(job("StopFailure", exitCode: 3))
        store.apply(event("UserPromptSubmit"))
        let state = try JSONSerialization.jsonObject(with: store.stateJSON(buddy: nil)) as? [String: Any]
        let kinds = (state?["sessions"] as? [[String: Any]])?.reduce(into: [String: String]()) {
            $0[$1["session_id"] as? String ?? ""] = $1["kind"] as? String
        }
        #expect(kinds == ["job-1": "job", "s1": "session"])
        let summary = try JSONSerialization.jsonObject(with: store.summaryJSON()) as? [String: Any]
        let jobs = (summary?["sessions"] as? [[String: Any]])?.compactMap { $0["job"] as? [String: Any] }
        #expect(jobs?.count == 1)
        #expect(jobs?.first?["command"] as? String == "make test")
        #expect(jobs?.first?["exit_code"] as? Int == 3)
    }

    @Test func archivedJobRoundTrips() throws {
        apply(job("StopFailure", exitCode: 2))
        let data = try JSONEncoder().encode(Array(store.sessions.values))
        let restored = try JSONDecoder().decode([SessionStore.Session].self, from: data)
        #expect(restored.first?.job == SessionStore.Job(command: "make test", exitCode: 2))
    }
}
