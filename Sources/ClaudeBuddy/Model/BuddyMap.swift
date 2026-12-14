import Foundation

/// Which buddy to show for which project, from ~/.claude-buddy/buddies.json:
///
///     {"my-repo": "bolt", "/Users/me/work": "puff", "~/scratch": "pip"}
///
/// A key starting with `/` or `~/` is a path prefix, matched on whole folders; any other key is a
/// project's folder name. The folder name wins over a prefix, and a longer prefix over a shorter one.
/// Entries naming a buddy that isn't installed (from a pack that was removed) are skipped.
struct BuddyMap: Equatable {
    var entries: [String: String] = [:]

    /// Reads the file; empty if it's missing or isn't a JSON object. Values that aren't strings are ignored.
    static func load(from url: URL) -> BuddyMap {
        guard let data = try? Data(contentsOf: url) else { return BuddyMap() }
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            NSLog("Claude Buddy: ignoring \(url.path): not a JSON object of project → buddy id")
            return BuddyMap()
        }
        return BuddyMap(entries: object.compactMapValues { $0 as? String })
    }

    /// The buddy ids for a session in `cwd`, best match first.
    func buddyIds(forCwd cwd: String, home: String = NSHomeDirectory()) -> [String] {
        guard !cwd.isEmpty else { return [] }
        let path = Self.normalized(cwd, home: home)
        let name = URL(fileURLWithPath: path).lastPathComponent
        let byName = entries.filter { !Self.isPath($0.key) && $0.key == name }.map(\.value)
        let byPrefix = entries
            .compactMap { key, id -> (String, String)? in
                guard Self.isPath(key) else { return nil }
                let prefix = Self.normalized(key, home: home)
                return path == prefix || path.hasPrefix(prefix + "/") ? (prefix, id) : nil
            }
            .sorted { $0.0.count != $1.0.count ? $0.0.count > $1.0.count : $0.0 < $1.0 }
            .map(\.1)
        return byName + byPrefix
    }

    /// The buddy for a session in `cwd`: the best match naming a buddy that exists (ids are matched
    /// ignoring case), or nil to show the default one.
    func character(forCwd cwd: String, home: String = NSHomeDirectory()) -> BuddyCharacter? {
        for id in buddyIds(forCwd: cwd, home: home) {
            if let character = BuddyCharacter(id: id)
                ?? BuddyCharacter.allCases.first(where: { $0.id.caseInsensitiveCompare(id) == .orderedSame }) {
                return character
            }
        }
        return nil
    }

    private static func isPath(_ key: String) -> Bool { key.hasPrefix("/") || key.hasPrefix("~/") || key == "~" }

    /// `~` expanded and trailing slashes dropped, so "/a/b/" and "/a/b" match the same folders.
    private static func normalized(_ path: String, home: String) -> String {
        var path = path
        if path == "~" || path.hasPrefix("~/") { path = home + path.dropFirst() }
        while path.hasSuffix("/") { path.removeLast() }
        return path
    }
}
