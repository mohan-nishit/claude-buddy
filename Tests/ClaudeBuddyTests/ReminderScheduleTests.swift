import Foundation
import Testing
@testable import ClaudeBuddy

struct ReminderScheduleTests {
    let since = Date(timeIntervalSince1970: 1_000_000)

    func minutes(_ m: Double) -> Date { since.addingTimeInterval(m * 60) }

    @Test func remindersAreDueAtFiveThenEveryTenMinutes() {
        #expect(ReminderSchedule.due(0, since: since) == minutes(5))
        #expect(ReminderSchedule.due(1, since: since) == minutes(15))
        #expect(ReminderSchedule.due(2, since: since) == minutes(25))
    }

    @Test func noRemindersPastTheLimit() {
        #expect(ReminderSchedule.due(ReminderSchedule.limit, since: since) == nil)
        #expect(ReminderSchedule.due(-1, since: since) == nil)
    }

    @Test func dueCountFollowsTheSchedule() {
        #expect(ReminderSchedule.dueCount(since: since, now: since) == 0)
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(4.9)) == 0)
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(5)) == 1)
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(14.9)) == 1)
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(15)) == 2)
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(25)) == 3)
    }

    @Test func dueCountIsCapped() {
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(24 * 60)) == ReminderSchedule.limit)
    }

    /// A clock that went backwards (or a change from the future) never counts as due.
    @Test func nothingDueBeforeTheStart() {
        #expect(ReminderSchedule.dueCount(since: since, now: minutes(-30)) == 0)
    }

    /// Every reminder that `due` schedules is counted by `dueCount` from that moment on.
    @Test func dueAndDueCountAgree() {
        for n in 0..<ReminderSchedule.limit {
            let at = ReminderSchedule.due(n, since: since)!
            #expect(ReminderSchedule.dueCount(since: since, now: at) == n + 1)
            #expect(ReminderSchedule.dueCount(since: since, now: at.addingTimeInterval(-1)) == n)
        }
    }

    @Test func notificationsAreUnavailableOutsideAnAppBundle() {
        // The test runner isn't an .app; touching UNUserNotificationCenter here would crash.
        #expect(!Notifications.isAvailable)
    }
}
