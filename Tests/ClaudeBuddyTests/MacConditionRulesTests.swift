import Foundation
import IOKit.pwr_mgt
import Testing
@testable import ClaudeBuddy

@MainActor
struct MacConditionRulesTests {
    typealias Rules = MacConditionRules
    let now = Date(timeIntervalSince1970: 1_000_000)

    func minutesAgo(_ m: Double) -> Date { now.addingTimeInterval(-m * 60) }

    func session(_ id: String, _ state: BuddyState, quietFor minutes: Double = 1,
                 background: [Double] = []) -> SessionStore.Session {
        var session = SessionStore.Session(id: id, cwd: "/tmp/\(id)", changedAt: minutesAgo(minutes), lastEventAt: minutesAgo(minutes))
        session.state = state
        for (i, quiet) in background.enumerated() {
            session.agents["bg\(i)"] = SessionStore.Subagent(type: nil, startedAt: minutesAgo(60), lastSeen: minutesAgo(quiet),
                                                              isBackground: true)
        }
        return session
    }

    // MARK: Working and keeping awake

    @Test func workingSessionsAndBackgroundAgentsCount() {
        let sessions = [session("a", .working), session("b", .finished, background: [2]), session("c", .idle),
                        session("d", .attention), session("e", .finished)]
        #expect(Rules.workingCount(sessions, now: now) == 2)
    }

    /// A permission prompt waits on you, so nothing is working.
    @Test func aPermissionPromptIsNotWorking() {
        var prompt = session("a", .attention)
        prompt.resumeState = .working
        #expect(!Rules.isWorking(prompt, now: now))
    }

    /// A lost Stop (or a foreground subagent left over in a working session) can't keep the Mac awake for hours.
    @Test func quietSessionsStopCounting() {
        #expect(Rules.isWorking(session("a", .working, quietFor: 29), now: now))
        #expect(!Rules.isWorking(session("a", .working, quietFor: 30), now: now))
        #expect(!Rules.isWorking(session("b", .finished, background: [31]), now: now))
        #expect(Rules.isWorking(session("b", .finished, quietFor: 50, background: [31, 5]), now: now))
    }

    @Test func nextQuietExpiryIsTheSoonest() {
        let sessions = [session("a", .working, quietFor: 10), session("b", .finished, background: [25]), session("c", .idle)]
        #expect(Rules.nextQuietExpiry(sessions, now: now) == now.addingTimeInterval(5 * 60))
        #expect(Rules.nextQuietExpiry([session("c", .idle)], now: now) == nil)
        // Already past: nothing left to wait for.
        #expect(Rules.nextQuietExpiry([session("a", .working, quietFor: 45)], now: now) == nil)
    }

    @Test func holdsAwakeOnlyWhenOnAndWorking() {
        #expect(Rules.holdsAwake(enabled: true, workingCount: 1))
        #expect(!Rules.holdsAwake(enabled: true, workingCount: 0))
        #expect(!Rules.holdsAwake(enabled: false, workingCount: 3))
    }

    // MARK: Battery

    @Test func batteryIsLowOnlyOnBatteryAtOrBelowTheThreshold() {
        #expect(Rules.batteryIsLow(BatteryStatus(onBattery: true, percent: 15), threshold: 15))
        #expect(!Rules.batteryIsLow(BatteryStatus(onBattery: true, percent: 16), threshold: 15))
        #expect(!Rules.batteryIsLow(BatteryStatus(onBattery: false, percent: 5), threshold: 15))
        #expect(!Rules.batteryIsLow(nil, threshold: 15))   // a desktop Mac
    }

    @Test func batteryWarnsOncePerDischarge() {
        var warning = BatteryWarning()
        func warns(_ battery: BatteryStatus?, working: Int = 2) -> Bool {
            warning.update(battery, threshold: 15, workingCount: working)
        }
        let low = BatteryStatus(onBattery: true, percent: 12)
        #expect(!warns(BatteryStatus(onBattery: true, percent: 40)))
        #expect(!warns(low, working: 0))   // nothing working: no warning yet
        #expect(warns(low))
        #expect(!warns(BatteryStatus(onBattery: true, percent: 9)))
        // Plugged in, then unplugged again, still low: a new discharge.
        #expect(!warns(BatteryStatus(onBattery: false, percent: 13)))
        #expect(warns(low, working: 1))
        // A desktop Mac never warns.
        var desktop = BatteryWarning()
        let warned = desktop.update(nil, threshold: 100, workingCount: 3)
        #expect(!warned)
    }

    // MARK: Offline errors

    @Test func failsOfflineWhileOfflineAndShortlyAfter() {
        #expect(Rules.failsOffline(online: false, onlineSince: nil, now: now))
        #expect(Rules.failsOffline(online: true, onlineSince: now.addingTimeInterval(-30), now: now))
        #expect(!Rules.failsOffline(online: true, onlineSince: now.addingTimeInterval(-61), now: now))
        #expect(!Rules.failsOffline(online: true, onlineSince: nil, now: now))
    }

    // MARK: Which prop shows

    func shown(_ change: (inout Rules.Inputs) -> Void) -> MacCondition? {
        var inputs = Rules.Inputs()
        change(&inputs)
        return Rules.shown(inputs)
    }

    @Test func nothingByDefault() {
        #expect(shown { _ in } == nil)
    }

    @Test func coffeeWhileKeepingAwake() {
        #expect(shown { $0.buddyState = .working; $0.workingCount = 1; $0.keepingAwake = true } == .awake)
        // A background agent after "Done!": the buddy shows Done, which takes over.
        #expect(shown { $0.buddyState = .finished; $0.workingCount = 1; $0.keepingAwake = true } == nil)
    }

    @Test func doneAndNeedsYouTakeOver() {
        for state in [BuddyState.finished, .attention] {
            #expect(shown {
                $0.buddyState = state; $0.workingCount = 1; $0.keepingAwake = true; $0.online = false
                $0.thermal = .critical; $0.battery = BatteryStatus(onBattery: true, percent: 3)
            } == nil)
        }
    }

    @Test func priorityIsBatteryThenOfflineThenHeatThenAwake() {
        var inputs = Rules.Inputs(buddyState: .working, workingCount: 2, keepingAwake: true,
                                  battery: BatteryStatus(onBattery: true, percent: 10), online: false, thermal: .serious)
        #expect(Rules.shown(inputs) == .lowBattery)
        inputs.battery?.onBattery = false
        #expect(Rules.shown(inputs) == .offline)
        inputs.online = true
        #expect(Rules.shown(inputs) == .hot)
        inputs.thermal = .fair
        #expect(Rules.shown(inputs) == .awake)
        #expect(MacCondition.allCases.sorted() == [.lowBattery, .offline, .hot, .awake])
    }

    @Test func batteryAndOfflineOnlyWhileWorking() {
        let idle = Rules.Inputs(battery: BatteryStatus(onBattery: true, percent: 5), online: false)
        #expect(Rules.shown(idle) == nil)
        var heat = idle
        heat.thermal = .critical
        #expect(Rules.shown(heat) == .hot)   // heat shows idle too
    }

    @Test func batteryWarningOffHidesTheBattery() {
        #expect(shown {
            $0.buddyState = .working; $0.workingCount = 1; $0.batteryWarning = false
            $0.battery = BatteryStatus(onBattery: true, percent: 5)
        } == nil)
        #expect(shown {
            $0.buddyState = .working; $0.workingCount = 1; $0.batteryThreshold = 25
            $0.battery = BatteryStatus(onBattery: true, percent: 20)
        } == .lowBattery)
    }

    @Test func onlySeriousOrCriticalHeatShows() {
        #expect(!Rules.isHot(.nominal))
        #expect(!Rules.isHot(.fair))
        #expect(Rules.isHot(.serious))
        #expect(Rules.isHot(.critical))
    }

    // MARK: The assertion itself

    /// The assertion macOS sees (as `pmset -g assertions` lists it), held and released.
    @Test func keepAwakeHoldsAndReleasesTheAssertion() {
        func ours() -> [[String: Any]] {
            var byProcess: Unmanaged<CFDictionary>?
            guard IOPMCopyAssertionsByProcess(&byProcess) == kIOReturnSuccess,
                  let all = byProcess?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
            return (all[NSNumber(value: getpid())] ?? []).filter {
                $0[kIOPMAssertionNameKey] as? String == "Claude Code sessions are working"
            }
        }
        let keepAwake = KeepAwake()
        keepAwake.set(true)
        keepAwake.set(true)   // holding twice is still one assertion
        #expect(keepAwake.isHeld)
        let held = ours()
        #expect(held.count == 1)
        #expect(held.first?[kIOPMAssertionTypeKey] as? String == kIOPMAssertionTypePreventUserIdleSystemSleep)
        keepAwake.set(false)
        #expect(!keepAwake.isHeld)
        #expect(ours().isEmpty)
    }
}
