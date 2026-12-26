import Darwin
import Foundation
import IOKit
import IOKit.ps

public struct SystemReader: Sendable {
    public init() {}

    public func cpu() -> CPUTicks? {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var cores: natural_t = 0
        var info: processor_info_array_t?
        var count: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &cores, &info, &count) == KERN_SUCCESS,
              let info
        else { return nil }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: info),
                vm_size_t(Int(count) * MemoryLayout<integer_t>.stride)
            )
        }
        var ticks = CPUTicks(busy: 0, total: 0)
        for core in 0..<Int(cores) {
            func state(_ index: Int32) -> UInt64 {
                UInt64(UInt32(bitPattern: info[core * Int(CPU_STATE_MAX) + Int(index)]))
            }
            let busy = state(CPU_STATE_USER) + state(CPU_STATE_SYSTEM) + state(CPU_STATE_NICE)
            ticks.busy += busy
            ticks.total += busy + state(CPU_STATE_IDLE)
        }
        return ticks
    }

    public func memory() -> MemoryUse? {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        var pageSize: vm_size_t = 0
        guard result == KERN_SUCCESS,
              host_page_size(host, &pageSize) == KERN_SUCCESS,
              let pressure = pressure()
        else { return nil }
        let internalPages = UInt64(statistics.internal_page_count)
        let purgeable = UInt64(statistics.purgeable_count)
        let pages = internalPages - min(purgeable, internalPages)
            + UInt64(statistics.wire_count)
            + UInt64(statistics.compressor_page_count)
        let total = ProcessInfo.processInfo.physicalMemory
        return MemoryUse(used: min(pages * UInt64(pageSize), total), total: total, pressure: pressure)
    }

    public func network() -> NetworkBytes? {
        var query: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&query, u_int(query.count), nil, &length, nil, 0) == 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&query, u_int(query.count), &buffer, &length, nil, 0) == 0 else { return nil }
        var bytes = NetworkBytes(received: [:], sent: [:])
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                let size = Int(header.ifm_msglen)
                guard size > 0 else { return }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= length {
                    let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    if let name = interfaceName(UInt32(message.ifm_index)), name.hasPrefix("en") {
                        bytes.received[name] = message.ifm_data.ifi_ibytes
                        bytes.sent[name] = message.ifm_data.ifi_obytes
                    }
                }
                offset += size
            }
        }
        return bytes
    }

    public func battery() -> BatteryUse? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(snapshot, source)?
                    .takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = description[kIOPSMaxCapacityKey] as? Int,
                  maximum > 0
            else { continue }
            return BatteryUse(
                percent: min(max(Int((Double(current) / Double(maximum) * 100).rounded()), 0), 100),
                cycles: cycleCount(),
                isPluggedIn: description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue
            )
        }
        return nil
    }

    public func power() -> PowerState {
        PowerState(battery: battery(), hasBattery: hasBattery())
    }

    private func hasBattery() -> Bool {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return false }
        defer { IOObjectRelease(service) }
        let isInstalled = IORegistryEntryCreateCFProperty(
            service, "BatteryInstalled" as CFString, kCFAllocatorDefault, 0
        )?.takeRetainedValue() as? Bool
        return isInstalled ?? true
    }

    private func pressure() -> MemoryPressure? {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else { return nil }
        switch level {
        case 1: return .normal
        case 2: return .warning
        case 4: return .critical
        default: return nil
        }
    }

    private func interfaceName(_ index: UInt32) -> String? {
        var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
        guard if_indextoname(index, &name) != nil else { return nil }
        return String(decoding: name.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }

    private func cycleCount() -> Int? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(service, "CycleCount" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Int
    }
}
