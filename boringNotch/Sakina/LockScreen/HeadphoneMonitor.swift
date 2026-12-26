import CoreAudio
import Defaults
import Foundation
import SakinaKit

@MainActor
final class HeadphoneMonitor {
    static let shared = HeadphoneMonitor()

    private nonisolated static let outputChanged: AudioObjectPropertyListenerProc = { _, _, _, _ in
        DispatchQueue.main.async {
            HeadphoneMonitor.shared.outputChanged()
        }
        return noErr
    }

    private nonisolated static let audioRestarted: AudioObjectPropertyListenerProc = { _, _, _, _ in
        DispatchQueue.main.async {
            HeadphoneMonitor.shared.listen()
        }
        return noErr
    }

    private var isStarted = false
    private var detector: HeadphoneDetector?
    private var followedJacks: Set<AudioObjectID> = []

    func start() {
        guard !isStarted else { return }
        isStarted = true
        listen()
    }

    private func listen() {
        let system = AudioObjectID(kAudioObjectSystemObject)
        for (selector, listener) in [
            (kAudioHardwarePropertyServiceRestarted, Self.audioRestarted),
            (kAudioHardwarePropertyDevices, Self.outputChanged),
            (kAudioHardwarePropertyDefaultOutputDevice, Self.outputChanged),
        ] {
            system.listen(to: .init(selector), with: listener)
        }
        followedJacks = []
        detector = nil
        outputChanged()
    }

    private func outputChanged() {
        guard let devices = AudioObjectID.devices, !devices.isEmpty else { return }
        followJacks(of: devices)
        let outputs = devices.compactMap(AudioOutput.init)
        guard detector != nil else {
            detector = HeadphoneDetector(connected: outputs)
            return
        }
        guard detector?.changed(to: .current, connected: outputs) == true,
              Defaults[.alertHeadphones]
        else { return }
        NotchSlotController.shared.post(.headphones())
    }

    private func followJacks(of devices: [AudioObjectID]) {
        followedJacks.formIntersection(devices)
        let source = AudioObjectPropertyAddress(kAudioDevicePropertyDataSource, scope: kAudioObjectPropertyScopeOutput)
        for device in devices
        where device.transport == .builtIn && device.hasOutput && !followedJacks.contains(device) {
            if device.listen(to: source, with: Self.outputChanged) {
                followedJacks.insert(device)
            }
        }
    }
}

private extension AudioOutput {
    static var current: AudioOutput? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard let device: AudioObjectID = system.value(of: .init(kAudioHardwarePropertyDefaultOutputDevice), or: 0),
              device != kAudioObjectUnknown
        else { return nil }
        return AudioOutput(device)
    }

    init?(_ device: AudioObjectID) {
        guard let uid = device.uid else { return nil }
        self.init(uid: uid, transport: device.transport, terminal: device.terminal)
    }
}

private extension AudioObjectID {
    static var devices: [AudioObjectID]? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyDevices)
        var size = UInt32(0)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return nil }
        var devices = [AudioObjectID](
            repeating: kAudioObjectUnknown, count: Int(size) / MemoryLayout<AudioObjectID>.stride
        )
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &devices) == noErr else { return nil }
        return devices
    }

    @discardableResult
    func listen(to address: AudioObjectPropertyAddress, with listener: AudioObjectPropertyListenerProc) -> Bool {
        var address = address
        AudioObjectRemovePropertyListener(self, &address, listener, nil)
        return AudioObjectAddPropertyListener(self, &address, listener, nil) == noErr
    }

    func value<Value: BitwiseCopyable>(of address: AudioObjectPropertyAddress, or initial: Value) -> Value? {
        var address = address
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        let status = AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value)
        return status == noErr && size == UInt32(MemoryLayout<Value>.size) ? value : nil
    }

    var uid: String? {
        var address = AudioObjectPropertyAddress(kAudioDevicePropertyDeviceUID)
        var uid: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &uid) == noErr else { return nil }
        return uid?.takeRetainedValue() as String?
    }

    var transport: AudioOutput.Transport {
        switch value(of: .init(kAudioDevicePropertyTransportType), or: UInt32(0)) {
        case kAudioDeviceTransportTypeBuiltIn: .builtIn
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: .bluetooth
        default: .other
        }
    }

    var terminal: AudioOutput.Terminal {
        let output = kAudioObjectPropertyScopeOutput
        let codes = [
            value(of: .init(kAudioDevicePropertyDataSource, scope: output), or: UInt32(0)),
            firstStream?.value(of: .init(kAudioStreamPropertyTerminalType), or: UInt32(0)),
        ]
        return codes.compactMap { $0.map(AudioOutput.Terminal.init) }.first { $0 != .unknown } ?? .unknown
    }

    var hasOutput: Bool {
        firstStream != nil
    }

    private var firstStream: AudioObjectID? {
        var address = AudioObjectPropertyAddress(kAudioDevicePropertyStreams, scope: kAudioObjectPropertyScopeOutput)
        var stream = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(self, &address, 0, nil, &size, &stream)
        return status == noErr && stream != kAudioObjectUnknown ? stream : nil
    }
}

private extension AudioObjectPropertyAddress {
    init(_ selector: AudioObjectPropertySelector, scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) {
        self.init(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }
}
