import Foundation
import IOKit
import Readout

package enum Machine {
    package static let chip: String = {
        var buffer = [CChar](repeating: 0, count: 256)
        var length = buffer.count
        guard sysctlbyname("machdep.cpu.brand_string", &buffer, &length, nil, 0) == 0 else { return "Mac" }
        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }()
    package static let ram = ProcessInfo.processInfo.physicalMemory
    package static let cores = ProcessInfo.processInfo.processorCount
}

private final class RegistryService {
    let name: String
    private var service: io_service_t = 0

    init(_ name: String) { self.name = name }
    deinit { disconnect() }

    func disconnect() {
        if service != 0 { IOObjectRelease(service) }
        service = 0
    }

    private func property(_ key: String) -> Any? {
        if service == 0 {
            service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(name))
        }
        guard service != 0 else { return nil }
        return IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    func graphicsLoad() -> Double? {
        guard let stats = property("PerformanceStatistics") as? [String: Any],
              let value = (stats["Device Utilization %"] as? NSNumber)?.doubleValue,
              (0...100).contains(value) else {
            disconnect()
            return nil
        }
        return value
    }

    func battery() -> Battery? {
        guard let current = (property("CurrentCapacity") as? NSNumber)?.doubleValue,
              let maximum = (property("MaxCapacity") as? NSNumber)?.doubleValue,
              maximum > 0, (0...maximum).contains(current) else {
            disconnect()
            return nil
        }
        return Battery(
            percent: 100 * current / maximum,
            connected: (property("ExternalConnected") as? NSNumber)?.boolValue ?? false,
            charging: (property("IsCharging") as? NSNumber)?.boolValue ?? false,
            cycles: (property("CycleCount") as? NSNumber)?.intValue
        )
    }
}

// All sampling and IOKit handles stay off the main actor. No subprocesses,
// privilege prompts, or network requests are needed.
package actor Sampler {
    private var cpu = ProcessorCounter()
    private var network = NetworkCounter()
    private var interfaces = [PBTraffic](repeating: PBTraffic(), count: 64)
    private var controller = Controller(chip: Machine.chip)
    private let gpu = RegistryService("IOAccelerator")
    private let battery = RegistryService("AppleSmartBattery")
    private var last: Reading?
    private var lastDisk = -Double.infinity
    private var lastBattery = -Double.infinity
    private var lastReconnect = -Double.infinity

    package init() {}

    package func reset() {
        cpu = ProcessorCounter()
        network = NetworkCounter()
        controller = Controller(chip: Machine.chip)
        gpu.disconnect()
        battery.disconnect()
        last = nil
        lastDisk = -.infinity
        lastBattery = -.infinity
        lastReconnect = -.infinity
    }

    package func sample() -> Reading {
        var result = Reading()
        var ticks = PBTicks()
        if pb_cpu(&ticks) { result.cpu = cpu.update(ticks) }
        result.gpu = gpu.graphicsLoad()

        var pages = PBPages()
        if pb_memory(&pages) { result.memory = Memory(total: Machine.ram, pages: pages) }
        var swap: UInt64 = 0
        if pb_swap(&swap) { result.swap = swap }

        let capacity = interfaces.count
        let count = pb_network(&interfaces, capacity)
        if count >= 0 {
            result.network = network.update(interfaces.prefix(Int(count)), time: result.time)
        }
        controller.populate(&result)
        if result.cpuTemperature == nil && result.gpuTemperature == nil &&
           result.power == nil && result.time - lastReconnect > 30 {
            lastReconnect = result.time
            controller = Controller(chip: Machine.chip)
        }

        if result.time - lastBattery >= 10 {
            lastBattery = result.time
            result.battery = battery.battery()
        } else {
            result.battery = last?.battery
        }
        if result.time - lastDisk >= 60 {
            lastDisk = result.time
            let url = FileManager.default.homeDirectoryForCurrentUser
            if let space = try? url.resourceValues(forKeys: [.volumeAvailableCapacityKey]).volumeAvailableCapacity {
                result.freeSpace = UInt64(max(0, space))
            }
        } else {
            result.freeSpace = last?.freeSpace
        }
        last = result
        return result
    }
}
