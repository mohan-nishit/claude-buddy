import AppKit

/// A release version like "1.2.0", "v1.2" or "1.3.0-beta.2", compared number by number (missing
/// numbers count as 0). A pre-release ("-beta.2") comes before the same version without one.
struct ReleaseVersion: Comparable, CustomStringConvertible {
    let numbers: [Int]
    let prerelease: String?

    init?(_ text: String) {
        var text = text.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("v") || text.hasPrefix("V") { text.removeFirst() }
        let parts = text.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
        let numbers = parts[0].split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !numbers.isEmpty, numbers.allSatisfy({ ($0 ?? -1) >= 0 }) else { return nil }
        self.numbers = numbers.map { $0! }
        prerelease = parts.count > 1 ? String(parts[1]) : nil
    }

    var description: String { numbers.map(String.init).joined(separator: ".") + (prerelease.map { "-\($0)" } ?? "") }

    static func < (a: Self, b: Self) -> Bool {
        for i in 0..<max(a.numbers.count, b.numbers.count) {
            let x = i < a.numbers.count ? a.numbers[i] : 0
            let y = i < b.numbers.count ? b.numbers[i] : 0
            if x != y { return x < y }
        }
        switch (a.prerelease, b.prerelease) {
        case (nil, _): return false
        case (_, nil): return true
        case let (x?, y?): return x.compare(y, options: .numeric) == .orderedAscending
        }
    }

    static func == (a: Self, b: Self) -> Bool { !(a < b) && !(b < a) }
}

/// Asks GitHub for the latest release, only when the user turns on "Check for Updates
/// Automatically" (then at launch and once a day) or chooses "Check for Updates…". Off by default:
/// otherwise the app makes no network connections of its own.
///
/// The repository comes from the ClaudeBuddyRepository key that build.sh puts in Info.plist (from
/// the git remote, or GitHub Actions); a build without one has no update check.
@MainActor
final class UpdateChecker: ObservableObject {
    struct Release: Equatable {
        let version: ReleaseVersion
        let tag: String
        let page: URL
    }

    enum CheckError: Error {
        case noRepository, badResponse(Int), unreadable
    }

    private static let automaticKey = "checkForUpdates"
    private static let interval: TimeInterval = 24 * 60 * 60

    static let repository: String? = {
        let repo = Bundle.main.object(forInfoDictionaryKey: "ClaudeBuddyRepository") as? String ?? ""
        return repo.range(of: "^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", options: .regularExpression) != nil ? repo : nil
    }()
    static let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"

    /// A release newer than this app, from the last check.
    @Published private(set) var available: Release?
    @Published var automatic: Bool {
        didSet {
            UserDefaults.standard.set(automatic, forKey: Self.automaticKey)
            schedule()
        }
    }
    private var timer: Timer?

    init() {
        automatic = UserDefaults.standard.bool(forKey: Self.automaticKey)
        schedule()
    }

    /// The latest release on GitHub, and whether it's newer than this app.
    @discardableResult
    func check() async throws -> (latest: Release, isNewer: Bool) {
        guard let repo = Self.repository,
              let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else { throw CheckError.noRepository }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw CheckError.badResponse(status) }
        guard let latest = Self.release(from: data) else { throw CheckError.unreadable }
        let isNewer = ReleaseVersion(Self.currentVersion).map { latest.version > $0 } ?? true
        available = isNewer ? latest : nil
        return (latest, isNewer)
    }

    /// The release in GitHub's /releases/latest response: its tag and page.
    nonisolated static func release(from data: Data) -> Release? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String, let version = ReleaseVersion(tag),
              let page = (json["html_url"] as? String).flatMap(URL.init(string:)),
              page.scheme == "https", page.host == "github.com" else { return nil }
        return Release(version: version, tag: tag, page: page)
    }

    private func schedule() {
        timer?.invalidate()
        timer = nil
        guard automatic, Self.repository != nil else { return }
        // Shortly after launch (or turning it on), then daily. Failures stay quiet: the next one retries.
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkQuietly() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard self?.automatic == true else { return }
            self?.checkQuietly()
        }
    }

    private func checkQuietly() {
        Task {
            do {
                try await check()
            } catch {
                NSLog("Claude Buddy: update check failed: \(error)")
            }
        }
    }
}
