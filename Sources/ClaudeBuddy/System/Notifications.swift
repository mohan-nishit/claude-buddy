import AppKit
import UserNotifications

/// macOS notifications, one per session (its id is the notification's), so a reminder replaces the
/// last one and acknowledging a session takes it out of Notification Center.
///
/// UNUserNotificationCenter crashes when the process isn't an app bundle (the tests, a bare binary),
/// so nothing touches it unless `isAvailable`. The notifications carry no sound: `Alerts` plays its
/// own, so it can follow the per-state sound settings.
@MainActor
final class Notifications: NSObject, UNUserNotificationCenterDelegate {
    /// Clicked a notification: the session it was about.
    var onClick: ((String) -> Void)?

    nonisolated static var isAvailable: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    private var center: UNUserNotificationCenter? {
        Self.isAvailable ? UNUserNotificationCenter.current() : nil
    }

    override init() {
        super.init()
        // Set early, so clicks on notifications from before a relaunch still reach us.
        center?.delegate = self
    }

    /// Asks for permission the first time (macOS shows its prompt once), then reports the answer.
    func requestAuthorization() async -> Bool {
        guard let center else { return false }
        do {
            return try await center.requestAuthorization(options: [.alert])
        } catch {
            NSLog("Claude Buddy: notification authorization failed: \(error)")
            return false
        }
    }

    func post(session: String, title: String, subtitle: String, body: String) {
        guard let center else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.subtitle = subtitle
        content.body = body
        content.userInfo = ["session": session]
        center.add(UNNotificationRequest(identifier: session, content: content, trigger: nil)) { error in
            if let error { NSLog("Claude Buddy: posting a notification failed: \(error)") }
        }
    }

    func remove(session: String) {
        center?.removeDeliveredNotifications(withIdentifiers: [session])
    }

    // Claude Buddy is never the active app, but show the banner even if it were.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let session = response.notification.request.content.userInfo["session"] as? String
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier, let session {
            DispatchQueue.main.async { MainActor.assumeIsolated { self.onClick?(session) } }
        }
        completionHandler()
    }
}
