import Foundation

/// Keeps tracked sessions in ~/.claude-buddy/sessions.json, so relaunching the app (an update, a
/// crash, logging out) doesn't forget what each session was doing.
@MainActor
enum SessionArchive {
    static let file = Settings.configDirectory.appendingPathComponent("sessions.json")

    private struct Contents: Codable {
        var version = 1
        var sessions: [SessionStore.Session]
    }

    /// The saved sessions; none if the file is missing, unreadable or from an incompatible version.
    static func load() -> [SessionStore.Session] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        do {
            let contents = try JSONDecoder().decode(Contents.self, from: data)
            return contents.version == 1 ? contents.sessions : []
        } catch {
            NSLog("Claude Buddy: ignoring unreadable \(file.path): \(error)")
            return []
        }
    }

    /// Writes atomically (a temp file renamed into place), readable by the user only.
    static func save(_ sessions: [SessionStore.Session]) {
        do {
            let data = try JSONEncoder().encode(Contents(sessions: sessions.sorted { $0.id < $1.id }))
            try FileManager.default.createDirectory(at: Settings.configDirectory, withIntermediateDirectories: true)
            try data.write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        } catch {
            NSLog("Claude Buddy: saving sessions failed: \(error)")
        }
    }
}
