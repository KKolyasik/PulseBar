import Foundation
import Testing
@testable import PulseCore

@Suite("Local hardware")
struct LiveTests {
    @Test func samplingAndWake() async throws {
        let sampler = Sampler()
        let first = await sampler.sample()
        #expect(first.cpu == nil && first.network == nil)
        try await Task.sleep(for: .milliseconds(510))
        let reading = await sampler.sample()
        let ram = try #require(reading.memory)
        #expect(ram.used > 0 && ram.used <= ram.total)
        let cpu = try #require(reading.cpu)
        #expect((0...100).contains(cpu))
        #expect(reading.network != nil)
        #expect(reading.swap != nil)
        #expect(reading.freeSpace != nil)
        if ProcessInfo.processInfo.environment["PULSE_CHECK_MAC16_8"] == "1" {
            #expect(Machine.chip == "Apple M4 Pro")
            #expect(Machine.ram == 24 * 1_073_741_824)
            #expect(reading.cpuTemperature != nil && reading.gpuTemperature != nil)
            #expect(reading.gpu != nil)
            #expect(reading.batteryTemperature != nil && reading.battery != nil)
            #expect(reading.power != nil)
            let fans = try #require(reading.fans)
            #expect(fans.count == 2)
            for fan in fans {
                let speed = try #require(fan.rpm)
                let maximum = try #require(fan.maximum)
                #expect(speed >= 0 && speed <= maximum + 100)
            }
        }
        await sampler.reset()
        let awake = await sampler.sample()
        #expect(awake.cpu == nil && awake.network == nil)
        #expect(awake.memory != nil && awake.freeSpace != nil)
    }
}
