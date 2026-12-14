import AppKit

/// Other apps' windows, from CGWindowListCopyWindowInfo. Their bounds and owners need no permission
/// (only window titles need Screen Recording, and we don't read them).
enum WindowList {
    struct Window {
        let pid: pid_t
        let frame: NSRect
    }

    /// Ordinary (layer 0), visible windows on screen, front to back, in AppKit coordinates. Leaves out ours.
    static func onScreen() -> [Window] {
        guard let primary = NSScreen.screens.first,
              let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return [] }
        let me = ProcessInfo.processInfo.processIdentifier
        return info.compactMap { window in
            guard (window[kCGWindowLayer as String] as? Int) == 0,
                  (window[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t, pid != me,
                  let dict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: dict) else { return nil }
            return Window(pid: pid, frame: PlacementMath.appKitRect(bounds, primaryHeight: primary.frame.height))
        }
    }
}
