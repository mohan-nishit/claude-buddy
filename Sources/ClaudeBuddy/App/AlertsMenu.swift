import AppKit

/// The Alerts ▸ submenu: a sound per state, notifications, reminders and quiet-in-front.
@MainActor
enum AlertsMenu {
    static func item(settings: Settings) -> NSMenuItem {
        let item = NSMenuItem(title: "Alerts", action: nil, keyEquivalent: "")
        let menu = NSMenu()
        menu.autoenablesItems = false

        menu.addItem(soundItem("Sound When Done", selected: settings.doneSound) { settings.doneSound = $0 })
        menu.addItem(soundItem("Sound When It Needs You", selected: settings.attentionSound) { settings.attentionSound = $0 })

        menu.addItem(.separator())
        // Permission is asked for the first time one is turned on (see Alerts). Not from a bare binary.
        let notifyAttention = ClosureMenuItem("Notify When It Needs You", checked: settings.notifyAttention) {
            settings.notifyAttention.toggle()
        }
        let notifyDone = ClosureMenuItem("Notify When Done", checked: settings.notifyDone) {
            settings.notifyDone.toggle()
        }
        for notify in [notifyAttention, notifyDone] {
            notify.isEnabled = Notifications.isAvailable
            menu.addItem(notify)
        }

        menu.addItem(.separator())
        let remind = ClosureMenuItem("Remind If Not Answered", checked: settings.remindersEnabled) {
            settings.remindersEnabled.toggle()
        }
        remind.toolTip = "Again after 5 minutes, then every 10 minutes (three times at most)"
        menu.addItem(remind)
        menu.addItem(ClosureMenuItem("Quiet When Its Terminal Is in Front", checked: settings.quietWhenTerminalFrontmost) {
            settings.quietWhenTerminalFrontmost.toggle()
        })

        item.submenu = menu
        return item
    }

    /// None, then every system sound; picking one plays it.
    private static func soundItem(_ title: String, selected: String, pick: @escaping (String) -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sounds = NSMenu()
        sounds.addItem(ClosureMenuItem("None", checked: selected.isEmpty) { pick("") })
        sounds.addItem(.separator())
        for name in Sounds.available {
            sounds.addItem(ClosureMenuItem(name, checked: selected == name) {
                pick(name)
                Sounds.play(name)
            })
        }
        item.submenu = sounds
        return item
    }
}
