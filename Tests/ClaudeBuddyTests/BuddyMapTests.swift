import Foundation
import Testing
@testable import ClaudeBuddy

/// ~/.claude-buddy/buddies.json: which buddy each project shows.
struct BuddyMapTests {
    let home = "/Users/me"

    func map(_ entries: [String: String]) -> BuddyMap { BuddyMap(entries: entries) }

    @Test func matchesTheProjectFolderName() {
        let m = map(["my-repo": "bolt"])
        #expect(m.character(forCwd: "/Users/me/code/my-repo", home: home) == .bolt)
        #expect(m.character(forCwd: "/Users/me/code/my-repo-2", home: home) == nil)
        // Only the last folder is the project's name.
        #expect(m.character(forCwd: "/Users/me/my-repo/sub", home: home) == nil)
    }

    @Test func matchesPathPrefixesOnWholeFolders() {
        let m = map(["/Users/me/work": "puff"])
        #expect(m.character(forCwd: "/Users/me/work", home: home) == .puff)
        #expect(m.character(forCwd: "/Users/me/work/api/src", home: home) == .puff)
        #expect(m.character(forCwd: "/Users/me/workshop", home: home) == nil)
    }

    @Test func expandsTildeAndIgnoresTrailingSlashes() {
        let m = map(["~/scratch/": "pip"])
        #expect(m.character(forCwd: "/Users/me/scratch/thing", home: home) == .pip)
        #expect(m.character(forCwd: "/Users/me/scratch/", home: home) == .pip)
        #expect(m.character(forCwd: "/Users/other/scratch", home: home) == nil)
    }

    @Test func nameBeatsPrefixAndLongerPrefixBeatsShorter() {
        let m = map(["/Users/me": "inky", "/Users/me/work": "puff", "api": "bolt"])
        #expect(m.character(forCwd: "/Users/me/work/api", home: home) == .bolt)
        #expect(m.character(forCwd: "/Users/me/work/web", home: home) == .puff)
        #expect(m.character(forCwd: "/Users/me/notes", home: home) == .inky)
    }

    @Test func skipsUnknownBuddiesAndMatchesIdsIgnoringCase() {
        let m = map(["api": "no-such-buddy", "/Users/me/work": "Sherlock"])
        #expect(m.character(forCwd: "/Users/me/work/api", home: home) == .sherlock)
    }

    @Test func noMatchWithoutAFolder() {
        #expect(map(["/": "bolt"]).character(forCwd: "", home: home) == nil)
        #expect(map([:]).character(forCwd: "/Users/me/x", home: home) == nil)
    }

    @Test func loadsAJSONObjectAndIgnoresAnythingElse() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("buddies.json")

        try Data(#"{"my-repo": "bolt", "/a": 3}"#.utf8).write(to: file)
        #expect(BuddyMap.load(from: file) == map(["my-repo": "bolt"]))
        try Data(#"["bolt"]"#.utf8).write(to: file)
        #expect(BuddyMap.load(from: file) == map([:]))
        try Data("not json".utf8).write(to: file)
        #expect(BuddyMap.load(from: file) == map([:]))
        #expect(BuddyMap.load(from: dir.appendingPathComponent("missing.json")) == map([:]))
    }
}
