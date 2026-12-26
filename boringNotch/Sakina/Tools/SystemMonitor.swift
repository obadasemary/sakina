import Foundation
import Observation
import SakinaKit

struct SystemReadings: Sendable {
    var cpu: CPUTicks?
    var memory: MemoryUse?
    var network: NetworkBytes?
    var battery: BatteryUse?

    static func current() -> SystemReadings {
        let reader = SystemReader()
        return SystemReadings(
            cpu: reader.cpu(), memory: reader.memory(), network: reader.network(), battery: reader.battery()
        )
    }
}

@MainActor
@Observable
final class SystemMonitor {
    static let shared = SystemMonitor()

    nonisolated static let longestLine = 30
    private static let interval: Duration = .seconds(2)
    private static let tolerance: Duration = .milliseconds(200)

    private(set) var points: [SystemRates] = []
    private(set) var cpu: Double?
    private(set) var network: (down: Double, up: Double)?
    private(set) var memory: MemoryUse?
    private(set) var battery: BatteryUse?

    private let read: () -> SystemReadings
    @ObservationIgnored private var pages: Set<UUID> = []
    @ObservationIgnored private var last: (readings: SystemReadings, time: ContinuousClock.Instant)?
    @ObservationIgnored private var timer: Task<Void, Never>?

    init(read: @escaping () -> SystemReadings = SystemReadings.current) {
        self.read = read
    }

    func start(for page: UUID) {
        guard pages.insert(page).inserted, timer == nil else { return }
        points = []
        cpu = nil
        network = nil
        last = nil
        sample()
        timer = Task { [weak self] in
            while (try? await Task.sleep(for: Self.interval, tolerance: Self.tolerance)) != nil, !Task.isCancelled {
                self?.sample()
            }
        }
    }

    func stop(for page: UUID) {
        pages.remove(page)
        if pages.isEmpty {
            stopAll()
        }
    }

    func stopAll() {
        pages.removeAll()
        timer?.cancel()
        timer = nil
    }

    private func sample() {
        let readings = read()
        let time = ContinuousClock.now
        memory = readings.memory
        battery = readings.battery
        defer { last = (readings, time) }
        guard let last else { return }
        cpu = Self.change(from: last.readings.cpu, to: readings.cpu, by: SystemMath.cpu)
        let seconds = last.time.duration(to: time) / .seconds(1)
        network = Self.change(from: last.readings.network, to: readings.network) { old, new in
            (
                SystemMath.rate(from: old.received, to: new.received, seconds: seconds),
                SystemMath.rate(from: old.sent, to: new.sent, seconds: seconds)
            )
        }
        points.append(SystemRates(cpu: cpu ?? 0, down: network?.down ?? 0, up: network?.up ?? 0))
        points = points.suffix(Self.longestLine)
    }

    private static func change<Reading, Change>(
        from old: Reading?, to new: Reading?, by change: (Reading, Reading) -> Change
    ) -> Change? {
        guard let old, let new else { return nil }
        return change(old, new)
    }
}
