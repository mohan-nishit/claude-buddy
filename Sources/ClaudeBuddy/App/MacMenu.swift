import AppKit

/// The Mac ▸ submenu: keep awake while working, the low-battery warning and quiet during calls.
@MainActor
enum MacMenu {
    static func item(settings: Settings) -> NSMenuItem {
        let item = NSMenuItem(title: "Mac", action: nil, keyEquivalent: "")
        let menu = NSMenu()
        menu.autoenablesItems = false

        let awake = ClosureMenuItem("Keep Awake While Working", checked: settings.keepAwakeWhileWorking) {
            settings.keepAwakeWhileWorking.toggle()
        }
        awake.toolTip = MacSettingsText.keepAwake
        menu.addItem(awake)

        menu.addItem(.separator())
        let battery = ClosureMenuItem("Warn When the Battery Is Low", checked: settings.lowBatteryWarning) {
            settings.lowBatteryWarning.toggle()
        }
        battery.toolTip = MacSettingsText.lowBattery
        menu.addItem(battery)
        for threshold in Settings.lowBatteryThresholds {
            let level = ClosureMenuItem("At \(threshold)%", checked: settings.lowBatteryThreshold == threshold) {
                settings.lowBatteryThreshold = threshold
            }
            level.indentationLevel = 1
            level.isEnabled = settings.lowBatteryWarning
            menu.addItem(level)
        }

        menu.addItem(.separator())
        let calls = ClosureMenuItem("Quiet During Calls", checked: settings.quietDuringCalls) {
            settings.quietDuringCalls.toggle()
        }
        calls.toolTip = MacSettingsText.quietDuringCalls
        menu.addItem(calls)

        item.submenu = menu
        return item
    }
}
