import Carbon.HIToolbox

/// One system-wide shortcut, through Carbon's RegisterEventHotKey: unlike watching every key
/// event, it needs no Accessibility permission. Lives as long as the app.
@MainActor
final class HotKey {
    private static let signature: OSType = 0x4342_6479   // "CBdy"
    private let onPress: () -> Void
    private var registered: EventHotKeyRef?

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let hotKey = Unmanaged<HotKey>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated { hotKey.onPress() }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    /// Replaces the shortcut (`.off` just removes it). False when another app already has it.
    func set(_ preset: Settings.HotKeyPreset) -> Bool {
        if let registered { UnregisterEventHotKey(registered) }
        registered = nil
        guard let key = preset.key else { return true }
        let id = EventHotKeyID(signature: Self.signature, id: 1)
        return RegisterEventHotKey(key.code, key.modifiers, id, GetApplicationEventTarget(), 0, &registered) == noErr
    }
}

extension Settings.HotKeyPreset {
    /// Carbon's virtual key code and modifier flags; nil when off.
    var key: (code: UInt32, modifiers: UInt32)? {
        switch self {
        case .off: nil
        case .controlOptionB: (UInt32(kVK_ANSI_B), UInt32(controlKey | optionKey))
        case .controlOptionCommandB: (UInt32(kVK_ANSI_B), UInt32(controlKey | optionKey | cmdKey))
        case .controlShiftB: (UInt32(kVK_ANSI_B), UInt32(controlKey | shiftKey))
        case .controlOptionJ: (UInt32(kVK_ANSI_J), UInt32(controlKey | optionKey))
        }
    }
}
