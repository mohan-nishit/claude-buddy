import AppKit
import Combine

/// When a "Need you!" nobody answers gets a reminder: 5 minutes after it started, then every
/// 10 minutes, three times at most.
enum ReminderSchedule {
    static let first: TimeInterval = 5 * 60
    static let interval: TimeInterval = 10 * 60
    static let limit = 3

    /// When reminder `n` (counting from 0) is due for an attention state that began at `since`; nil past the limit.
    static func due(_ n: Int, since: Date) -> Date? {
        guard n >= 0, n < limit else { return nil }
        return since.addingTimeInterval(first + Double(n) * interval)
    }

    /// How many reminders are due by `now`.
    static func dueCount(since: Date, now: Date) -> Int {
        let elapsed = now.timeIntervalSince(since)
        guard elapsed >= first else { return 0 }
        return min(limit, Int((elapsed - first) / interval) + 1)
    }
}

/// Sounds and notifications for sessions that become done or need you, and reminders for the ones
/// left waiting. Watches the store rather than hooking into it: a session alerts when it newly
/// reaches a waiting state (or flips between "Need you!" and an error), like the buddy does.
///
/// Reminders use one timer, set for the next one due, so nothing ticks while all is quiet.
@MainActor
final class Alerts {
    private struct Seen {
        let state: BuddyState
        let isError: Bool
    }

    private struct Reminder {
        let since: Date
        var sent = 0
    }

    private let store: SessionStore
    private let settings: Settings
    let notifications = Notifications()
    private var seen: [String: Seen] = [:]
    private var reminders: [String: Reminder] = [:]
    private var timer: Timer?
    private var subscriptions = Set<AnyCancellable>()

    init(store: SessionStore, settings: Settings) {
        self.store = store
        self.settings = settings
        // Sessions restored at launch don't alert again; their reminders start over from now.
        let now = Date()
        for session in store.sessions.values {
            seen[session.id] = Seen(state: session.state, isError: session.isError)
            if session.state == .attention { reminders[session.id] = Reminder(since: now) }
        }
        store.$sessions.dropFirst()
            .sink { [weak self] sessions in self?.update(sessions) }
            .store(in: &subscriptions)
        // @Published fires before the value is stored, so hop to the next turn.
        settings.$remindersEnabled.receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.schedule() }
            .store(in: &subscriptions)
        // Ask for permission when a notification setting is first turned on, not at launch.
        authorizeWhenTurnedOn(settings.$notifyAttention, \.notifyAttention)
        authorizeWhenTurnedOn(settings.$notifyDone, \.notifyDone)
    }

    /// Called when macOS won't show our notifications (and the setting was turned back off).
    var onNotificationsDenied: (() -> Void)?

    /// No sounds for now (on a call, with Quiet During Calls), whatever the sound settings say.
    var isQuiet: () -> Bool = { false }
    /// An error happening now happened offline (said in its notification).
    var failsOffline: () -> Bool = { false }

    private func authorizeWhenTurnedOn(_ publisher: Published<Bool>.Publisher, _ setting: ReferenceWritableKeyPath<Settings, Bool>) {
        publisher.dropFirst().removeDuplicates().filter { $0 }
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, await !self.notifications.requestAuthorization() else { return }
                    self.settings[keyPath: setting] = false
                    self.onNotificationsDenied?()
                }
            }
            .store(in: &subscriptions)
    }

    private func update(_ sessions: [String: SessionStore.Session]) {
        for session in sessions.values {
            let old = seen[session.id]
            let changed = old?.state != session.state || old?.isError != session.isError
            guard changed else { continue }
            if session.state.isWaiting {
                // A snoozed session stays quiet; its reminders still count, and play once it's lifted.
                if !session.isSnoozed { alert(session) }
            } else if old?.state.isWaiting == true {
                notifications.remove(session: session.id)
            }
            reminders[session.id] = session.state == .attention ? Reminder(since: session.changedAt) : nil
        }
        for id in seen.keys where sessions[id] == nil {
            reminders[id] = nil
            notifications.remove(session: id)
        }
        seen = sessions.mapValues { Seen(state: $0.state, isError: $0.isError) }
        schedule()
    }

    private func schedule() {
        timer?.invalidate()
        timer = nil
        guard settings.remindersEnabled,
              let next = reminders.values.compactMap({ ReminderSchedule.due($0.sent, since: $0.since) }).min() else { return }
        let timer = Timer(fire: max(next, Date()), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.remind() }
        }
        timer.tolerance = 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func remind() {
        let now = Date()
        for (id, reminder) in reminders {
            let due = ReminderSchedule.dueCount(since: reminder.since, now: now)
            guard due > reminder.sent else { continue }
            // Once, however many were missed (asleep, or reminders just turned back on).
            reminders[id]?.sent = due
            if let session = store.sessions[id], session.state == .attention, !session.isSnoozed {
                alert(session, reminder: true)
            }
        }
        schedule()
    }

    private func alert(_ session: SessionStore.Session, reminder: Bool = false) {
        if settings.quietWhenTerminalFrontmost && terminalIsFrontmost(session) { return }
        if settings.soundsEnabled && !isQuiet() { Sounds.play(settings.sound(for: session.state)) }
        guard settings.notifies(session.state) else { return }
        let (title, body): (String, String) = switch session.state {
        case .attention where session.isError: ("Oops!", !reminder && failsOffline() ? "Claude stopped on an error, while offline" : "Claude stopped on an error")
        case .attention: ("Need you!", session.waitingMessage ?? session.pendingTool.map { "Wants to use \($0)" } ?? "Waiting for your input")
        default: ("Done!", "Claude finished")
        }
        let waited = Int(Date().timeIntervalSince(session.changedAt) / 60)
        notifications.post(session: session.id, title: title, subtitle: store.name(of: session),
                           body: reminder ? "\(body) · still waiting after \(waited) min" : body)
    }

    private func terminalIsFrontmost(_ session: SessionStore.Session) -> Bool {
        guard let terminal = session.terminal,
              let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else { return false }
        return front == TerminalFocus.app(for: terminal)?.bundleId || front == terminal.bundleId
    }
}
