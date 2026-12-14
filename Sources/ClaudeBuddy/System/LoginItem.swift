import ServiceManagement

/// Launch at login via the system's login items (System Settings › General › Login Items).
@MainActor
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Returns false if the user still has to approve it in System Settings (which is then opened).
    @discardableResult
    static func setEnabled(_ enabled: Bool) throws -> Bool {
        if enabled {
            try SMAppService.mainApp.register()
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
                return false
            }
        } else {
            try SMAppService.mainApp.unregister()
        }
        return true
    }

    /// Turns it on or off for the menu and the Settings window: nil when that simply worked, or
    /// else what to tell the user.
    static func change(to enabled: Bool) -> (title: String, subtitle: String)? {
        do {
            if try !setEnabled(enabled) { return ("Almost there", "Allow it in Login Items") }
        } catch {
            NSLog("Claude Buddy: login item change failed: \(error)")
            return ("Couldn't change", "Launch at Login")
        }
        return nil
    }
}
