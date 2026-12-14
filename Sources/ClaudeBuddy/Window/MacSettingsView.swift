import SwiftUI

/// What the Mac settings do, shared by the Settings window and the Mac ▸ menu's tooltips.
enum MacSettingsText {
    static let keepAwake = "While a session works, the Mac doesn't go to sleep on its own. The display still sleeps"
    static let lowBattery = "On battery, while a session works. Notifies too if Notify When It Needs You is on"
    static let quietDuringCalls = "While another app uses the microphone or a camera: no sounds, and the buddy fades until it needs you"
}

/// The Settings window's Mac tab: keep awake, the low-battery warning and quiet during calls.
struct MacSettingsSections: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Section {
            Toggle(isOn: $settings.keepAwakeWhileWorking) {
                labeled("Keep Awake While Working", MacSettingsText.keepAwake)
            }
        } footer: {
            footnote("A coffee cup beside the buddy shows when it's doing this. Closing the lid still puts a MacBook to sleep, unless it's connected to power and an external display.")
        }
        Section {
            Toggle(isOn: $settings.lowBatteryWarning) {
                labeled("Warn When the Battery Is Low", MacSettingsText.lowBattery)
            }
            Picker("At", selection: $settings.lowBatteryThreshold) {
                ForEach(Settings.lowBatteryThresholds, id: \.self) { threshold in Text("\(threshold)%").tag(threshold) }
            }
            .pickerStyle(.segmented)
            .disabled(!settings.lowBatteryWarning)
        } footer: {
            footnote("Once per discharge, until the Mac is plugged in. Macs without a battery never warn.")
        }
        Section {
            Toggle(isOn: $settings.quietDuringCalls) {
                labeled("Quiet During Calls", MacSettingsText.quietDuringCalls)
            }
        } footer: {
            footnote("Mute Sounds and Ghost Mode stay as you set them. Screen sharing alone can't be detected.")
        }
    }

    private func labeled(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func footnote(_ text: String) -> some View {
        Text(text).font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
