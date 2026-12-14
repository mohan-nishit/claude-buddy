import Foundation

/// Jobs: any command run with `buddy-run` (scripts/buddy-run), shown beside the Claude Code sessions.
///
/// A job reuses the session events, marked `"kind":"job"` with the command's name: UserPromptSubmit
/// when it has run for a few seconds (and again every 5 minutes, as a heartbeat), Stop when it exits
/// 0, StopFailure with its `exit_code` otherwise, and SessionEnd when it was interrupted. So it goes
/// Working, then Done or Oops!, through the same rules as a session. What's different:
///
/// - it's named after its command ("make test · api-server"), and tagged "job" in the list;
/// - it never starts again: a start arriving after its end (hooks post in the background, so they
///   can overtake each other) is ignored;
/// - once you've seen it done or failed, it's gone, rather than sitting idle in the list;
/// - one still working that missed its heartbeats (buddy-run was killed outright) is dropped.
extension SessionStore {
    struct Job: Codable, Equatable {
        /// Sanitized; "job" when buddy-run sent nothing usable.
        var command: String
        /// Set when it ended, by Stop (0) or StopFailure.
        var exitCode: Int?
    }

    /// A working job that hasn't been heard from for this long (buddy-run beats every 5 minutes) is dropped.
    static let jobStaleAfter: TimeInterval = 15 * 60
    nonisolated static let maxCommandLength = 40

    /// Marks the session as a job and records how it exited. False when the event is a job's start
    /// arriving after its end, which is dropped.
    static func updateJob(_ session: inout Session, with event: HookEvent) -> Bool {
        guard event.kind == "job" else { return true }
        if event.hookEventName == "UserPromptSubmit", session.job != nil, session.state.isWaiting { return false }
        var job = session.job ?? Job(command: "job")
        if let command = sanitized(event.command, maxLength: maxCommandLength) { job.command = command }
        if let code = event.exitCode { job.exitCode = code }
        session.job = job
        return true
    }

    /// A job still working that missed its heartbeats: its buddy-run was killed without a word.
    static func isLostJob(_ session: Session, now: Date) -> Bool {
        session.job != nil && session.state == .working && now.timeIntervalSince(session.lastEventAt) >= jobStaleAfter
    }
}

extension SessionStore.Session {
    /// "Working · 3m", "Done", "Failed · exit 2".
    func jobStatusLine(now: Date = Date()) -> String {
        switch state {
        case .attention where isError:
            return job?.exitCode.map { "Failed · exit \($0)" } ?? "Failed"
        case .working:
            return workingFor(now: now).map { "Working · \(Self.duration($0))" } ?? "Working"
        case .finished, .attention:
            return "Done"
        case .idle:
            return "Idle"
        }
    }
}
