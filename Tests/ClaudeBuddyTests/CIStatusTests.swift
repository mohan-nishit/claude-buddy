import Foundation
import Testing
@testable import ClaudeBuddy

struct CIStatusTests {
    /// What `gh run list --limit 1 --json status,conclusion,url,workflowName` prints.
    func gh(_ status: String, _ conclusion: String, url: String = "https://github.com/me/app/actions/runs/123") -> Data {
        Data(#"[{"conclusion":"\#(conclusion)","status":"\#(status)","url":"\#(url)","workflowName":"CI"}]"#.utf8)
    }

    @Test func parsesTheLatestRun() {
        let run = CIRun.parse(gh("completed", "failure"))
        #expect(run == CIRun(status: "completed", conclusion: "failure",
                             url: URL(string: "https://github.com/me/app/actions/runs/123")!, workflow: "CI"))
        #expect(run?.indicator == .failing)
    }

    @Test(arguments: [
        ("completed", "success", CIRun.Indicator.passing),
        ("completed", "failure", .failing), ("completed", "timed_out", .failing),
        ("completed", "startup_failure", .failing), ("completed", "action_required", .failing),
        ("completed", "cancelled", .neutral), ("completed", "skipped", .neutral), ("completed", "neutral", .neutral),
        ("in_progress", "", .running), ("queued", "", .running), ("waiting", "", .running), ("pending", "", .running),
    ])
    func indicator(_ c: (String, String, CIRun.Indicator)) {
        #expect(CIRun.indicator(status: c.0, conclusion: c.1) == c.2)
        #expect(CIRun.parse(gh(c.0, c.1))?.indicator == c.2)
    }

    @Test func missingConclusionWhileRunning() {
        let data = Data(#"[{"status":"in_progress","url":"https://github.com/me/app/actions/runs/1","workflowName":"Build"}]"#.utf8)
        #expect(CIRun.parse(data)?.indicator == .running)
        #expect(CIRun.parse(data)?.workflow == "Build")
    }

    @Test(arguments: [
        "http://github.com/me/app/actions/runs/1", "https://github.com.evil.example/x", "https://evil.example/github.com",
        "https://user@github.com/me/app", "https://github.com:8443/me/app", "javascript:alert(1)", "file:///etc/passwd", "",
    ])
    func onlyGitHubPages(_ url: String) {
        #expect(CIRun.parse(gh("completed", "failure", url: url)) == nil)
    }

    @Test(arguments: ["", "[]", "{}", "not json", #"[{"status":1}]"#, #"[{"conclusion":"failure"}]"#])
    func unreadable(_ text: String) {
        #expect(CIRun.parse(Data(text.utf8)) == nil)
    }

    @Test func outcomes() {
        let run = CIRun.parse(gh("completed", "success"))!
        #expect(CIMonitor.outcome(status: 0, stdout: gh("completed", "success"), stderr: Data()) == .run(run))
        #expect(CIMonitor.outcome(status: 0, stdout: Data("[]\n".utf8), stderr: Data()) == .noRuns)
        #expect(CIMonitor.outcome(status: 0, stdout: Data("oops".utf8), stderr: Data()) == .failed)
        let loggedOut = Data("To get started with GitHub CLI, please run:  gh auth login\n".utf8)
        #expect(CIMonitor.outcome(status: 4, stdout: Data(), stderr: loggedOut) == .notLoggedIn)
        let notGitHub = Data("none of the git remotes configured for this repository point to a known GitHub host.\n".utf8)
        #expect(CIMonitor.outcome(status: 1, stdout: Data(), stderr: notGitHub) == .failed)
    }

    @Test func keyNeedsABranchAndAnAbsoluteFolder() {
        var session = SessionStore.Session(id: "s", cwd: "/code/app", changedAt: Date(), lastEventAt: Date())
        #expect(CIMonitor.key(for: session) == nil)
        session.branch = "fix/login"
        #expect(CIMonitor.key(for: session) == CIMonitor.Key(cwd: "/code/app", branch: "fix/login"))
        session.branch = "--exec=evil"
        #expect(CIMonitor.key(for: session) == nil)
        session.branch = "main"
        session.cwd = "relative/app"
        #expect(CIMonitor.key(for: session) == nil)
    }

    @MainActor @Test func badgeLooks() {
        #expect(CIBadge.look(.failing)?.help == "failed")
        #expect(CIBadge.look(.passing)?.label == "CI")
        #expect(CIBadge.look(.running) != nil)
        #expect(CIBadge.look(.neutral) == nil)
    }
}
