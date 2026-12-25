import Foundation
import Testing
import SakinaKit

struct SystemSampleTests {
    @Test func cpuIsBusyOverTotal() {
        let old = CPUTicks(busy: 100, total: 400)
        let new = CPUTicks(busy: 130, total: 520)
        #expect(SystemMath.cpu(from: old, to: new) == 0.25)
    }

    @Test func noNewTicksIsZeroNotNaN() {
        let ticks = CPUTicks(busy: 100, total: 400)
        #expect(SystemMath.cpu(from: ticks, to: ticks) == 0)
    }

    @Test func cpuNeverGoesAboveOne() {
        let old = CPUTicks(busy: 100, total: 400)
        let new = CPUTicks(busy: 200, total: 450)
        #expect(SystemMath.cpu(from: old, to: new) == 1)
    }

    @Test func aCounterThatWentBackIsZero() {
        let old = CPUTicks(busy: 100, total: 400)
        #expect(SystemMath.cpu(from: old, to: CPUTicks(busy: 90, total: 500)) == 0)
        #expect(SystemMath.cpu(from: old, to: CPUTicks(busy: 110, total: 300)) == 0)
        #expect(SystemMath.rate(from: ["en0": 500, "en1": 100], to: ["en0": 200, "en1": 300], seconds: 2) == 100)
    }

    @Test func aCounterThatWrappedAt32BitsStillCounts() {
        let wrap: UInt64 = 1 << 32
        #expect(SystemMath.rate(from: ["en0": wrap - 1_024], to: ["en0": 3_072], seconds: 2) == 2_048)
    }

    @Test func aCounterThatWasResetIsZero() {
        #expect(SystemMath.rate(from: ["en0": 1_000_000], to: ["en0": 0], seconds: 2) == 0)
        let past32Bits: UInt64 = 1 << 33
        #expect(SystemMath.rate(from: ["en0": past32Bits], to: ["en0": 1_024], seconds: 2) == 0)
        #expect(SystemMath.rate(from: ["en0": .max], to: ["en0": 1_024], seconds: 2) == 0)
        #expect(SystemMath.rate(from: ["en0": .max], to: ["en0": UInt64.max - 1], seconds: 2) == 0)
    }

    @Test func aWrapCountsOnlyBelowHalfTheRange() {
        let top = UInt64(UInt32.max)
        let half: UInt64 = 1 << 31
        #expect(SystemMath.rate(from: ["en0": top], to: ["en0": half - 2], seconds: 1) == Double(half - 1))
        #expect(SystemMath.rate(from: ["en0": top], to: ["en0": half - 1], seconds: 1) == 0)
    }

    @Test func anInterfaceThatJustAppearedAddsNothing() {
        #expect(SystemMath.rate(from: ["en0": 100], to: ["en0": 300, "en5": 9_000], seconds: 2) == 100)
        #expect(SystemMath.rate(from: ["en0": 100, "en5": 9_000], to: ["en0": 300], seconds: 2) == 100)
    }

    @Test func rateUsesTheRealTimeBetweenSamples() {
        #expect(SystemMath.rate(from: ["en0": 1_000_000], to: ["en0": 7_000_000], seconds: 3) == 2_000_000)
    }

    @Test func everyInterfaceIsAddedUp() {
        #expect(SystemMath.rate(from: ["en0": 0, "en1": 0], to: ["en0": 100, "en1": 300], seconds: 2) == 200)
    }

    @Test func noTimePassedIsZero() {
        #expect(SystemMath.rate(from: ["en0": 1], to: ["en0": 100], seconds: 0) == 0)
        #expect(SystemMath.rate(from: ["en0": 1], to: ["en0": 100], seconds: -1) == 0)
    }

    @Test func theRealReadingsAreSane() throws {
        let reader = SystemReader()
        let cpu = try #require(reader.cpu())
        #expect(cpu.total > 0)
        #expect(cpu.busy <= cpu.total)
        let memory = try #require(reader.memory())
        #expect(memory.used > 0)
        #expect(memory.used <= memory.total)
        #expect(memory.total == ProcessInfo.processInfo.physicalMemory)
        if let network = reader.network() {
            #expect(network.received.keys.allSatisfy { $0.hasPrefix("en") })
            #expect(Set(network.received.keys) == Set(network.sent.keys))
        }
        if let battery = reader.battery() {
            #expect((0...100).contains(battery.percent))
            #expect((battery.cycles ?? 0) >= 0)
        }
    }
}
