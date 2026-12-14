import Foundation
import IOKit.ps
import IOKit.pwr_mgt

/// Keeps the Mac from going to sleep on its own while held, like `caffeinate -i`: an IOKit
/// `PreventUserIdleSystemSleep` assertion, listed by `pmset -g assertions` under Claude Buddy.
///
/// Only idle sleep: the display still sleeps (and locks) as usual, and closing the lid, choosing
/// Sleep or a nearly empty battery still put the Mac to sleep. macOS drops the assertion if the
/// app quits or crashes.
@MainActor
final class KeepAwake {
    private var assertion: IOPMAssertionID?

    var isHeld: Bool { assertion != nil }

    func set(_ hold: Bool) {
        if hold, assertion == nil {
            var id = IOPMAssertionID(0)
            let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                                     IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                     "Claude Code sessions are working" as CFString, &id)
            if result == kIOReturnSuccess {
                assertion = id
            } else {
                NSLog("Claude Buddy: keeping the Mac awake failed: \(result)")
            }
        } else if !hold, let id = assertion {
            IOPMAssertionRelease(id)
            assertion = nil
        }
    }
}

/// The internal battery's level and whether the Mac runs on it. macOS tells us when either changes
/// (`IOPSNotificationCreateRunLoopSource`: plugging in or out, and each percent), so nothing polls.
/// A Mac without a battery has no status, and no run-loop source is added.
@MainActor
final class BatteryMonitor {
    private(set) var status: BatteryStatus?
    var onChange: ((BatteryStatus?) -> Void)?
    private var source: CFRunLoopSource?

    func start() {
        status = Self.read()
        guard status != nil, source == nil else { return }
        let context = Unmanaged.passUnretained(self).toOpaque()
        // A C callback: no captures, the monitor comes back through the context (it lives as long as the app).
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let monitor = Unmanaged<BatteryMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { monitor.changed() }
        }, context)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.source = source
    }

    private func changed() {
        let status = Self.read()
        guard status != self.status else { return }
        self.status = status
        onChange?(status)
    }

    /// The internal battery, or nil when there's none (desktop Macs; a UPS doesn't count).
    nonisolated static func read() -> BatteryStatus? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = description[kIOPSCurrentCapacityKey] as? Int,
                  let max = description[kIOPSMaxCapacityKey] as? Int, max > 0 else { continue }
            let onBattery = description[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue
            return BatteryStatus(onBattery: onBattery, percent: current * 100 / max)
        }
        return nil
    }
}
