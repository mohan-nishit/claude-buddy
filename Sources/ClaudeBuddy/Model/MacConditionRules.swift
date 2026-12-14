import Foundation

/// A condition of the Mac shown as a small prop beside (or on) the buddy. Declared in priority
/// order: when several apply, the first wins (the most pressing to act on, then the least).
enum MacCondition: Int, CaseIterable, Comparable {
    /// On battery, at or below the warning level, while a session works.
    case lowBattery
    /// No network connection while a session works.
    case offline
    /// The Mac is running hot (thermal state serious or critical).
    case hot
    /// Keeping the Mac awake for a working session (the coffee cup).
    case awake

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    var label: String {
        switch self {
        case .lowBattery: "Low battery"
        case .offline: "Offline"
        case .hot: "Running hot"
        case .awake: "Keeping awake"
        }
    }
}

/// The internal battery, as IOKit's power sources report it.
struct BatteryStatus: Equatable {
    /// Running on the battery (not on the power adapter).
    var onBattery: Bool
    var percent: Int
}

/// The decisions behind the Mac conditions, as pure functions of their inputs, so they can be tested
/// without a battery, a network or a microphone.
enum MacConditionRules {
    /// A working session (or background subagent) with no hook activity for this long has most
    /// likely lost its stop event (Claude Code was killed, the terminal closed), so it stops keeping
    /// the Mac awake. Claude Code's own tool calls time out well before this.
    static let quietLimit: TimeInterval = 30 * 60
    /// An error within this long after the network came back still counts as failing offline: Claude
    /// Code retries for a while before it gives up.
    static let offlineGrace: TimeInterval = 60

    /// Working now: its turn is running, or a subagent it left running in the background is. Either
    /// only while it's been heard from in the last `quietLimit`. Snoozed sessions count: they still work.
    static func isWorking(_ session: SessionStore.Session, now: Date) -> Bool {
        (session.state == .working && now.timeIntervalSince(session.lastEventAt) < quietLimit)
            || session.agents.values.contains { $0.isBackground && now.timeIntervalSince($0.lastSeen) < quietLimit }
    }

    static func workingCount<S: Sequence>(_ sessions: S, now: Date) -> Int where S.Element == SessionStore.Session {
        sessions.filter { isWorking($0, now: now) }.count
    }

    /// When the next working session (or background subagent) goes quiet for `quietLimit`, so the
    /// assertion can be released then without polling; nil when nothing is working.
    static func nextQuietExpiry<S: Sequence>(_ sessions: S, now: Date) -> Date? where S.Element == SessionStore.Session {
        var times: [Date] = []
        for session in sessions {
            if session.state == .working { times.append(session.lastEventAt.addingTimeInterval(quietLimit)) }
            times += session.agents.values.filter(\.isBackground).map { $0.lastSeen.addingTimeInterval(quietLimit) }
        }
        return times.filter { $0 > now }.min()
    }

    /// Hold the keep-awake assertion: the setting is on and something is working.
    static func holdsAwake(enabled: Bool, workingCount: Int) -> Bool {
        enabled && workingCount > 0
    }

    /// On battery at or below `threshold` percent. Desktop Macs (no battery) never are.
    static func batteryIsLow(_ battery: BatteryStatus?, threshold: Int) -> Bool {
        guard let battery else { return false }
        return battery.onBattery && battery.percent <= threshold
    }

    static func isHot(_ thermal: ProcessInfo.ThermalState) -> Bool {
        thermal == .serious || thermal == .critical
    }

    /// An error now counts as failing offline: the network is down, or came back less than
    /// `offlineGrace` ago.
    static func failsOffline(online: Bool, onlineSince: Date?, now: Date) -> Bool {
        guard online else { return true }
        return onlineSince.map { now.timeIntervalSince($0) < offlineGrace } ?? false
    }

    /// Everything that decides which prop shows.
    struct Inputs: Equatable {
        /// What the buddy shows (the top session's state, idle with none).
        var buddyState: BuddyState = .idle
        var workingCount = 0
        var keepingAwake = false
        var battery: BatteryStatus?
        var batteryWarning = true
        var batteryThreshold = 15
        var online = true
        var thermal: ProcessInfo.ThermalState = .nominal
    }

    /// The one prop to show, or nil. Done!, Need you! and Oops! take over, as they do the mini clones,
    /// so props show only while the buddy shows Idle or Working. Then the first that applies, in
    /// `MacCondition` order: low battery, offline (both only while something works), hot, keeping awake.
    static func shown(_ inputs: Inputs) -> MacCondition? {
        guard !inputs.buddyState.isWaiting else { return nil }
        let working = inputs.workingCount > 0
        if working && inputs.batteryWarning && batteryIsLow(inputs.battery, threshold: inputs.batteryThreshold) { return .lowBattery }
        if working && !inputs.online { return .offline }
        if isHot(inputs.thermal) { return .hot }
        if inputs.keepingAwake { return .awake }
        return nil
    }
}

/// The low-battery notification goes out once per discharge: when the battery first drops to the
/// warning level while a session works, and not again until the Mac has been plugged in.
struct BatteryWarning {
    private(set) var warned = false

    /// Feed it every change; true when the notification should go out now.
    mutating func update(_ battery: BatteryStatus?, threshold: Int, workingCount: Int) -> Bool {
        guard let battery, battery.onBattery else {
            warned = false
            return false
        }
        guard !warned, workingCount > 0, battery.percent <= threshold else { return false }
        warned = true
        return true
    }
}
