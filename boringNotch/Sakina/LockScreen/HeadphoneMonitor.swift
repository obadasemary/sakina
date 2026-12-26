import CoreAudio
import Defaults
import Foundation
import SakinaKit

@MainActor
final class HeadphoneMonitor {
    static let shared = HeadphoneMonitor()

    private var detector: HeadphoneDetector?

    func start() {
        guard detector == nil else { return }
        detector = HeadphoneDetector(current: AudioOutput.current)
        var address = AudioObjectPropertyAddress(kAudioHardwarePropertyDefaultOutputDevice)
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, .main) { _, _ in
            MainActor.assumeIsolated {
                HeadphoneMonitor.shared.outputChanged()
            }
        }
    }

    private func outputChanged() {
        guard detector?.changed(to: AudioOutput.current) == true, Defaults[.alertHeadphones] else { return }
        NotchSlotController.shared.post(.headphones())
    }
}

private extension AudioOutput {
    static var current: AudioOutput? {
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard let device: AudioObjectID = system.value(of: .init(kAudioHardwarePropertyDefaultOutputDevice), or: 0),
              device != kAudioObjectUnknown,
              let uid = device.uid
        else { return nil }
        return AudioOutput(uid: uid, transport: device.transport, terminal: device.terminal)
    }
}

private extension AudioObjectID {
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
