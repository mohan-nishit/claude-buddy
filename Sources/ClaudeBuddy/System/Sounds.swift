import AppKit

/// Soft built-in system sounds, so no audio assets ship with the app.
enum Sounds {
    /// The system alert sounds (Basso, Blow, … Tink), by name, for the sound menus.
    static let available: [String] = {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: "/System/Library/Sounds")) ?? []
        let names = files.filter { $0.hasSuffix(".aiff") }.map { String($0.dropLast(5)) }.sorted()
        return names.isEmpty ? ["Glass", "Ping"] : names
    }()

    /// Plays a system sound by name; "" (None) plays nothing.
    static func play(_ name: String) {
        guard !name.isEmpty else { return }
        // A fresh instance each time: a named NSSound that is still playing won't play again.
        (NSSound(named: NSSound.Name(name))?.copy() as? NSSound)?.play()
    }
}
