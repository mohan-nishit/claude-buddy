import AppKit

/// Brings iTerm2 to the front on one session, matched by iTerm2's per-session `unique id`
/// (the part of $ITERM_SESSION_ID after the colon).
///
/// Uses AppleScript in-process rather than iTerm2's Python API: it needs no iTerm2 setting or
/// Python runtime, only a one-time macOS Automation permission prompt ("Claude Buddy wants to
/// control iTerm"). Runs on the main thread (NSAppleScript requires it); a lookup over a few dozen
/// sessions takes well under 100 ms, and the script gives up after 5 s if iTerm2 is unresponsive.
@MainActor
enum ITermFocus {
    static let bundleIdentifier = TerminalFocus.iTerm.bundleId

    static func focus(uniqueId: String) -> TerminalFocus.Result {
        guard let source = script(uniqueId: uniqueId) else { return .tabClosed }
        // Don't let a click launch iTerm2.
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty else {
            return .notRunning
        }

        let (output, error) = TerminalFocus.runAppleScript(source)
        if let error { return error }
        return output == "focused" ? .focused : .tabClosed
    }

    /// The script that selects the session, or nil for an ID that doesn't look like iTerm2's.
    nonisolated static func script(uniqueId: String) -> String? {
        // The ID is pasted into the script source, so only accept what iTerm2 IDs look like.
        guard TerminalInfo.matches(uniqueId, TerminalInfo.itermIdPattern) else { return nil }
        return """
        with timeout of 5 seconds
            tell application id "\(TerminalFocus.iTerm.bundleId)"
                repeat with w in windows
                    repeat with t in tabs of w
                        repeat with s in sessions of t
                            if (unique id of s) is "\(uniqueId)" then
                                try
                                    if miniaturized of w then set miniaturized of w to false
                                end try
                                select w
                                tell t to select
                                tell s to select
                                activate
                                return "focused"
                            end if
                        end repeat
                    end repeat
                end repeat
            end tell
        end timeout
        return "missing"
        """
    }
}
