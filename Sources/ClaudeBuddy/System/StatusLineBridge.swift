import Foundation

/// Whether Claude Code's status line runs the bridge (hooks/claude-buddy-statusline.sh), which reports
/// each session's context and cost. Optional: without it the buddy works the same, just without
/// those. Only reads ~/.claude/settings.json; install-hooks.sh sets it up.
@MainActor
enum StatusLineBridge {
    enum Status: Equatable {
        /// statusLine runs the bridge, and it's the one this version ships.
        case installed
        /// statusLine runs the bridge, but the copy in ~/.claude-buddy is missing or from another version.
        case outdated
        /// statusLine runs something else (your own, kept as it is), or nothing.
        case notInstalled(hasOwnStatusLine: Bool)
    }

    static let bridgeFile = Settings.configDirectory.appendingPathComponent("claude-buddy-statusline.sh")
    static let bundledBridge = Bundle.main.resourceURL?.appendingPathComponent("hooks/claude-buddy-statusline.sh")

    /// Whether `settings` (nil when there's no file) has a statusLine command running the bridge, and
    /// whether it has a status line at all.
    nonisolated static func registration(settings: Data?) -> (bridge: Bool, any: Bool) {
        guard let settings, let json = try? JSONSerialization.jsonObject(with: settings) as? [String: Any],
              let statusLine = json["statusLine"] as? [String: Any] else { return (false, false) }
        let command = statusLine["command"] as? String ?? ""
        return (command.contains("claude-buddy-statusline.sh"), true)
    }

    static func current() -> Status {
        let (bridge, any) = registration(settings: try? Data(contentsOf: HookRegistration.settingsFile))
        guard bridge else { return .notInstalled(hasOwnStatusLine: any) }
        guard FileManager.default.isExecutableFile(atPath: bridgeFile.path) else { return .outdated }
        guard let bundled = bundledBridge.flatMap({ try? Data(contentsOf: $0) }) else { return .installed }
        return (try? Data(contentsOf: bridgeFile)) == bundled ? .installed : .outdated
    }
}
