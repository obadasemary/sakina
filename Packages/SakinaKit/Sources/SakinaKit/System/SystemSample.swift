public struct CPUTicks: Equatable, Sendable {
    public var busy: UInt64
    public var total: UInt64

    public init(busy: UInt64, total: UInt64) {
        self.busy = busy
        self.total = total
    }
}

public enum MemoryPressure: Sendable {
    case normal, warning, critical
}

public struct MemoryUse: Equatable, Sendable {
    public var used: UInt64
    public var total: UInt64
    public var pressure: MemoryPressure

    public init(used: UInt64, total: UInt64, pressure: MemoryPressure) {
        self.used = used
        self.total = total
        self.pressure = pressure
    }
}

public struct NetworkBytes: Equatable, Sendable {
    public var received: [String: UInt64]
    public var sent: [String: UInt64]

    public init(received: [String: UInt64], sent: [String: UInt64]) {
        self.received = received
        self.sent = sent
    }
}

public struct BatteryUse: Equatable, Sendable {
    public var percent: Int
    public var cycles: Int?
    public var isPluggedIn: Bool

    public init(percent: Int, cycles: Int?, isPluggedIn: Bool) {
        self.percent = percent
        self.cycles = cycles
        self.isPluggedIn = isPluggedIn
    }
}

public struct SystemRates: Equatable, Sendable {
    public var cpu: Double
    public var down: Double
    public var up: Double

    public init(cpu: Double, down: Double, up: Double) {
        self.cpu = cpu
        self.down = down
        self.up = up
    }
}

public enum SystemMath {
    public static func cpu(from old: CPUTicks, to new: CPUTicks) -> Double {
        guard new.total > old.total, new.busy >= old.busy else { return 0 }
        return min(Double(new.busy - old.busy) / Double(new.total - old.total), 1)
    }

    public static func rate(from old: [String: UInt64], to new: [String: UInt64], seconds: Double) -> Double {
        guard seconds > 0 else { return 0 }
        let bytes = new.reduce(0.0) { sum, interface in
            guard let before = old[interface.key] else { return sum }
            return sum + Double(step(from: before, to: interface.value))
        }
        return bytes / seconds
    }

    private static func step(from old: UInt64, to new: UInt64) -> UInt64 {
        if new >= old { return new - old }
        guard old <= UInt64(UInt32.max) else { return 0 }
        let wrapped = new + (1 << 32) - old
        return wrapped < 1 << 31 ? wrapped : 0
    }
}
