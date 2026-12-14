import AppKit
import Combine

/// The latest GitHub Actions run on a branch, as `gh run list --json status,conclusion,url,workflowName`
/// reports it.
struct CIRun: Equatable {
    enum Indicator: Equatable {
        case passing, failing, running
        /// Cancelled, skipped and the like: nothing worth showing.
        case neutral
    }

    let status: String
    let conclusion: String
    /// Always an https://github.com/… page (`isGitHubPage`).
    let url: URL
    let workflow: String

    var indicator: Indicator { Self.indicator(status: status, conclusion: conclusion) }

    /// Running until it's completed; then failing for the conclusions that mean the code (or the run)
    /// is broken, passing for success, and neutral for the rest.
    static func indicator(status: String, conclusion: String) -> Indicator {
        guard status == "completed" else { return .running }
        switch conclusion {
        case "success": return .passing
        case "failure", "timed_out", "startup_failure", "action_required": return .failing
        default: return .neutral
        }
    }

    /// The first run in gh's JSON array. Nil when there's none, or it isn't what gh prints, or its
    /// URL isn't a GitHub page.
    static func parse(_ data: Data) -> CIRun? {
        guard let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]],
              let run = list.first,
              let status = run["status"] as? String,
              let url = (run["url"] as? String).flatMap(URL.init(string:)), isGitHubPage(url) else { return nil }
        return CIRun(status: status, conclusion: run["conclusion"] as? String ?? "",
                     url: url, workflow: SessionStore.sanitized(run["workflowName"] as? String, maxLength: 40) ?? "CI")
    }

    /// Only https://github.com/… is ever opened.
    static func isGitHubPage(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "github.com" && url.user == nil && url.password == nil && url.port == nil
    }
}

/// Shows the CI status of each session's branch, only when the user turns on "Show CI Status"
/// (off by default). While it's on and there are sessions, it runs the GitHub CLI every few minutes
/// in each session's folder: `gh run list --branch <branch> --limit 1 --json …`. gh does the network
/// request (to api.github.com, with the user's own login); the app only reads what gh prints.
///
/// gh must be installed (Homebrew or MacPorts; the app's PATH has neither) and logged in. A folder
/// that isn't a GitHub repository, or a branch with no runs, simply shows nothing.
@MainActor
final class CIMonitor: ObservableObject {
    static let shared = CIMonitor()

    /// A session's folder and branch: what gh is asked about.
    struct Key: Hashable {
        let cwd: String
        let branch: String
    }

    /// What one `gh run list` came back with.
    enum Outcome: Equatable {
        case run(CIRun)
        case noRuns
        case notLoggedIn
        /// Not a GitHub repository, a network error, a timeout…: show nothing for now.
        case failed
    }

    private static let enabledKey = "ciStatus"
    private static let intervalKey = "ciStatusMinutes"
    static let intervals = [2, 5, 10]
    static let ghPaths = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/opt/local/bin/gh"]
    /// gh is stopped if it takes longer than this.
    nonisolated static let timeout: TimeInterval = 20

    @Published var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: Self.enabledKey)
            checkedAt = [:]
            if !enabled { runs = [:]; problem = nil }
            update()
        }
    }
    /// How often each branch is checked again.
    @Published var minutes: Int {
        didSet {
            UserDefaults.standard.set(minutes, forKey: Self.intervalKey)
            timer?.invalidate()
            timer = nil
            update()
        }
    }
    /// The latest run per folder and branch, from the last check.
    @Published private(set) var runs: [Key: CIRun] = [:]
    /// Why nothing can be checked (no gh, or not logged in), for Settings.
    @Published private(set) var problem: String?

    private weak var store: SessionStore?
    private var subscription: AnyCancellable?
    private var timer: Timer?
    private var checkedAt: [Key: Date] = [:]
    private var checking = false

    private init() {
        enabled = UserDefaults.standard.bool(forKey: Self.enabledKey)
        let saved = UserDefaults.standard.integer(forKey: Self.intervalKey)
        minutes = Self.intervals.contains(saved) ? saved : 5
    }

    /// Follows the store's sessions: new branches are checked a moment after they show up.
    func watch(_ store: SessionStore) {
        self.store = store
        subscription = store.$sessions
            .debounce(for: .seconds(2), scheduler: DispatchQueue.main)
            .sink { [weak self] _ in self?.update() }
        update()
    }

    /// The latest run for this session's branch, if CI status is on and there is one.
    func run(for session: SessionStore.Session) -> CIRun? {
        Self.key(for: session).flatMap { runs[$0] }
    }

    /// Opens a run's page on GitHub (only ever a github.com page).
    static func open(_ run: CIRun) {
        guard CIRun.isGitHubPage(run.url) else { return }
        NSWorkspace.shared.open(run.url)
    }

    /// For the snapshots: what to show, without asking gh.
    func show(_ runs: [Key: CIRun]) {
        self.runs = runs
    }

    nonisolated static func key(for session: SessionStore.Session) -> Key? {
        guard let branch = SessionStore.validBranch(session.branch), session.cwd.hasPrefix("/") else { return nil }
        return Key(cwd: session.cwd, branch: branch)
    }

    /// Runs the timer only while it's on and there are sessions, forgets branches no session is on
    /// any more, and checks new ones right away.
    private func update() {
        let keys = Set(store?.sessions.values.compactMap(Self.key(for:)) ?? [])
        runs = runs.filter { keys.contains($0.key) }
        checkedAt = checkedAt.filter { keys.contains($0.key) }
        guard enabled, !keys.isEmpty else {
            timer?.invalidate()
            timer = nil
            return
        }
        if timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: TimeInterval(minutes * 60), repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.check(all: true) }
            }
            timer?.tolerance = 30
        }
        check(all: false)
    }

    /// Checks every branch (on the timer), or only the ones not checked yet; one at a time, off the
    /// main thread.
    private func check(all: Bool) {
        guard enabled, !checking, let store else { return }
        let keys = Set(store.sessions.values.compactMap(Self.key(for:)))
            .filter { all || checkedAt[$0] == nil }
            .sorted { ($0.cwd, $0.branch) < ($1.cwd, $1.branch) }
        guard !keys.isEmpty else { return }
        guard let gh = Self.ghPaths.first(where: FileManager.default.isExecutableFile(atPath:)) else {
            problem = "gh isn't installed (brew install gh)"
            return
        }
        checking = true
        Task {
            loop: for key in keys {
                guard enabled else { break }
                checkedAt[key] = Date()
                switch await Self.latestRun(gh: gh, key: key) {
                case .run(let run):
                    runs[key] = run
                    problem = nil
                case .noRuns:
                    runs[key] = nil
                    problem = nil
                case .notLoggedIn:
                    // Try again on the timer, not on every session change.
                    problem = "gh isn't logged in (gh auth login)"
                    for key in keys { checkedAt[key] = Date() }
                    break loop
                case .failed:
                    runs[key] = nil
                }
            }
            checking = false
            // Sessions that showed up meanwhile.
            if problem == nil { check(all: false) }
        }
    }

    /// Runs `gh run list` for one branch on a background thread, stopping it after `timeout`.
    nonisolated static func latestRun(gh: String, key: Key) async -> Outcome {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: runGh(gh, key: key))
            }
        }
    }

    private nonisolated static func runGh(_ gh: String, key: Key) -> Outcome {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: key.cwd, isDirectory: &isFolder), isFolder.boolValue else { return .failed }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gh)
        process.arguments = ["run", "list", "--branch", key.branch, "--limit", "1",
                             "--json", "status,conclusion,url,workflowName"]
        process.currentDirectoryURL = URL(fileURLWithPath: key.cwd, isDirectory: true)
        var environment = ProcessInfo.processInfo.environment
        // gh runs git, which the app's minimal PATH may not reach; and nothing interactive.
        environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/opt/local/bin:/usr/bin:/bin"
        environment["GH_PROMPT_DISABLED"] = "1"
        environment["GH_NO_UPDATE_NOTIFIER"] = "1"
        environment["NO_COLOR"] = "1"
        process.environment = environment
        let output = Pipe(), errors = Pipe()
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        do {
            try process.run()
        } catch {
            return .failed
        }
        let stop = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: stop)
        // Read stderr alongside, so neither pipe can fill up and stall gh.
        var stderr = Data()
        let readErrors = DispatchWorkItem { stderr = errors.fileHandleForReading.readDataToEndOfFile() }
        DispatchQueue.global().async(execute: readErrors)
        let stdout = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        readErrors.wait()
        stop.cancel()
        guard process.terminationReason == .exit else { return .failed }
        return outcome(status: process.terminationStatus, stdout: stdout, stderr: stderr)
    }

    /// What gh's exit status and output mean.
    nonisolated static func outcome(status: Int32, stdout: Data, stderr: Data) -> Outcome {
        guard status == 0 else {
            let message = String(decoding: stderr, as: UTF8.self)
            return message.contains("gh auth login") ? .notLoggedIn : .failed
        }
        if let list = try? JSONSerialization.jsonObject(with: stdout) as? [Any], list.isEmpty { return .noRuns }
        return CIRun.parse(stdout).map(Outcome.run) ?? .failed
    }
}
