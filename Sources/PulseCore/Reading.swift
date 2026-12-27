import Foundation
import Readout

package struct Memory: Sendable {
    package let total: UInt64
    package let apps: UInt64
    package let wired: UInt64
    package let compressed: UInt64

    package var used: UInt64 { min(total, apps + wired + compressed) }
    package var fraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    init(total: UInt64, pages: PBPages) {
        self.total = total
        // File-backed cache and purgeable anonymous pages are reclaimable.
        apps = (pages.anonymous - min(pages.anonymous, pages.purgeable)) * pages.pageSize
        wired = pages.wired * pages.pageSize
        compressed = pages.compressed * pages.pageSize
    }
}

package struct Fan: Sendable {
    package let rpm: Double?
    package let maximum: Double?
}

package struct Battery: Sendable {
    package let percent: Double
    package let connected: Bool
    package let charging: Bool
    package let cycles: Int?
}

package struct Bandwidth: Sendable {
    package let incoming: Double
    package let outgoing: Double
}

package struct Reading: Sendable {
    package var time = ProcessInfo.processInfo.systemUptime
    package var cpu: Double?
    package var gpu: Double?
    package var memory: Memory?
    package var swap: UInt64?
    package var cpuTemperature: Double?
    package var gpuTemperature: Double?
    package var batteryTemperature: Double?
    package var fans: [Fan]?
    package var power: Double?
    package var battery: Battery?
    package var network: Bandwidth?
    package var freeSpace: UInt64?

    package init() {}

    package var fastestFan: Double? { fans?.compactMap(\.rpm).max() }
}

package struct History: Sendable {
    package private(set) var samples: [Reading] = []
    package static let duration: TimeInterval = 60
    package init() {}

    package mutating func append(_ reading: Reading) {
        if let previous = samples.last, reading.time <= previous.time { samples.removeAll() }
        let cutoff = reading.time - Self.duration
        samples.removeAll { $0.time < cutoff }
        samples.append(reading)
        if samples.count > 90 { samples.removeFirst(samples.count - 90) }
    }
}

struct ProcessorCounter {
    private var previous: PBTicks?

    mutating func update(_ next: PBTicks) -> Double? {
        defer { previous = next }
        guard let old = previous else { return nil }
        // Each kernel counter can independently roll over at UInt32.max.
        let active = UInt64(next.user &- old.user) + UInt64(next.system &- old.system)
                   + UInt64(next.nice &- old.nice)
        let ticks = active + UInt64(next.idle &- old.idle)
        return ticks == 0 ? nil : 100 * Double(active) / Double(ticks)
    }
}

struct NetworkCounter {
    private var previous: [UInt32: PBTraffic] = [:]
    private var lastTime: TimeInterval?

    mutating func update(_ interfaces: ArraySlice<PBTraffic>, time: TimeInterval) -> Bandwidth? {
        defer {
            previous.removeAll(keepingCapacity: true)
            for link in interfaces { previous[link.index] = link }
            lastTime = time
        }
        guard let lastTime, time > lastTime else { return nil }
        var incoming = 0.0
        var outgoing = 0.0
        for link in interfaces {
            guard let old = previous[link.index] else { continue }
            if link.received >= old.received { incoming += Double(link.received - old.received) }
            if link.sent >= old.sent { outgoing += Double(link.sent - old.sent) }
        }
        return Bandwidth(incoming: incoming / (time - lastTime), outgoing: outgoing / (time - lastTime))
    }
}
