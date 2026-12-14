import CoreAudio
import CoreMediaIO
import Foundation

/// Whether the Mac looks like it's on a call: another app is recording from a microphone, or a
/// camera is on. Core Audio and CoreMediaIO report both as they change (property listeners), so
/// nothing polls, and reading them needs no microphone or camera permission.
///
/// The microphone is checked per process (Core Audio's process objects, macOS 14 and later): one with
/// an input stream running, other than Claude Buddy. A device's own "running somewhere" flag would
/// also be set by sound playing on a headset that is both speaker and microphone.
@MainActor
final class CallMonitor {
    private(set) var onCall = false
    var onChange: ((Bool) -> Void)?
    private var started = false
    private var processes: Set<AudioObjectID> = []
    private var cameras: Set<CMIOObjectID> = []
    private let ownPID = getpid()

    func start() {
        guard !started else { return }
        started = true
        var processList = Self.audioAddress(kAudioHardwarePropertyProcessObjectList)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &processList, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.watchProcesses() }
        }
        var deviceList = Self.cameraAddress(CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices))
        CMIOObjectAddPropertyListenerBlock(CMIOObjectID(kCMIOObjectSystemObject), &deviceList, .main) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.watchCameras() }
        }
        watchProcesses()
        watchCameras()
    }

    /// Listens to each new audio client's input; the listeners go away with their processes.
    private func watchProcesses() {
        let current = Set(Self.audioObjects(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList))
        for process in current.subtracting(processes) {
            var address = Self.audioAddress(kAudioProcessPropertyIsRunningInput)
            AudioObjectAddPropertyListenerBlock(process, &address, .main) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.update() }
            }
        }
        processes = current
        update()
    }

    private func watchCameras() {
        let current = Set(Self.cameraDevices())
        for camera in current.subtracting(cameras) {
            var address = Self.cameraAddress(CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere))
            CMIOObjectAddPropertyListenerBlock(camera, &address, .main) { [weak self] _, _ in
                MainActor.assumeIsolated { self?.update() }
            }
        }
        cameras = current
        update()
    }

    private func update() {
        let microphone = processes.contains { process in
            Self.audioUInt32(process, kAudioProcessPropertyIsRunningInput) == 1
                && Self.audioUInt32(process, kAudioProcessPropertyPID).map { pid_t(bitPattern: $0) } != ownPID
        }
        let camera = cameras.contains { Self.cameraIsRunning($0) }
        let onCall = microphone || camera
        guard onCall != self.onCall else { return }
        self.onCall = onCall
        onChange?(onCall)
    }

    // MARK: Core Audio

    private nonisolated static func audioAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private nonisolated static func audioObjects(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var address = audioAddress(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &objects) == noErr else { return [] }
        return Array(objects.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    private nonisolated static func audioUInt32(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32? {
        var address = audioAddress(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : nil
    }

    // MARK: CoreMediaIO

    private nonisolated static func cameraAddress(_ selector: CMIOObjectPropertySelector) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(mSelector: selector, mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
                                  mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
    }

    private nonisolated static func cameraDevices() -> [CMIOObjectID] {
        var address = cameraAddress(CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices))
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var devices = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &address, 0, nil, size, &used, &devices) == noErr else { return [] }
        return Array(devices.prefix(Int(used) / MemoryLayout<CMIOObjectID>.size))
    }

    private nonisolated static func cameraIsRunning(_ device: CMIOObjectID) -> Bool {
        var address = cameraAddress(CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere))
        var value: UInt32 = 0
        var used: UInt32 = 0
        return CMIOObjectGetPropertyData(device, &address, 0, nil, UInt32(MemoryLayout<UInt32>.size), &used, &value) == noErr
            && value != 0
    }
}
