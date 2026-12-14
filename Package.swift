// swift-tools-version:6.0
import Foundation
import PackageDescription

// Buddy packs (see Sources/ClaudeBuddy/Packs/README.md) are folders, or symlinks to folders, of
// Swift files compiled into the app. Keep their other files (README, LICENSE, images) out of it.
let packsDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Sources/ClaudeBuddy/Packs")
let packExtras: [String] = {
    let fm = FileManager.default
    let packs = (try? fm.contentsOfDirectory(atPath: packsDirectory.path)) ?? []
    return packs.filter { !$0.hasPrefix(".") }.flatMap { pack -> [String] in
        let folder = packsDirectory.appendingPathComponent(pack).resolvingSymlinksInPath()
        var isFolder: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isFolder) else { return [] }
        guard isFolder.boolValue else { return pack.hasSuffix(".swift") ? [] : ["Packs/\(pack)"] }
        let files = fm.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        return (files?.allObjects as? [URL] ?? [])
            .filter { $0.pathExtension != "swift" && !$0.hasDirectoryPath }
            .map { "Packs/\(pack)/" + $0.resolvingSymlinksInPath().path.dropFirst(folder.path.count + 1) }
    }
}()

let package = Package(
    name: "ClaudeBuddy",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ClaudeBuddy",
            path: "Sources/ClaudeBuddy",
            exclude: packExtras,
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        // Run with scripts/test.sh (Swift Testing, which ships with the Command Line Tools).
        .testTarget(
            name: "ClaudeBuddyTests",
            dependencies: ["ClaudeBuddy"],
            path: "Tests/ClaudeBuddyTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
