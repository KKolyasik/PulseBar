import Foundation
import Readout
import Testing
@testable import PulseCore

@Suite("Sampling and units")
struct CoreTests {
    @Test func processorComputesDeltasIncludingNiceTime() {
        var counter = ProcessorCounter()
        let start = PBTicks(user: 50, system: 60, nice: 100, idle: 300)
        #expect(counter.update(start) == nil)
        #expect(counter.update(start) == nil)
        #expect(counter.update(PBTicks(user: 65, system: 68, nice: 102, idle: 375)) == 25)
        #expect(counter.update(PBTicks(user: 65, system: 68, nice: 102, idle: 400)) == 0)
        #expect(counter.update(PBTicks(user: 85, system: 68, nice: 102, idle: 400)) == 100)
    }

    @Test func processorHandlesIndependentTickWrap() {
        var counter = ProcessorCounter()
        _ = counter.update(PBTicks(user: .max - 9, system: 0, nice: 0, idle: 10))
        #expect(counter.update(PBTicks(user: 10, system: 0, nice: 0, idle: 70)) == 25)
    }

    @Test func memoryUsesKernelPageSizeAndExcludesDiscardablePages() {
        let pages = PBPages(anonymous: 400, purgeable: 100, wired: 100, compressed: 50, pageSize: 16384)
        let ram = Memory(total: 600 * 16384, pages: pages)
        #expect(ram.apps == 300 * 16384)
        #expect(ram.wired == 100 * 16384)
        #expect(ram.compressed == 50 * 16384)
        #expect(ram.fraction == 0.75)
        let inconsistent = PBPages(anonymous: 0, purgeable: 10, wired: 10, compressed: 10, pageSize: 4096)
        let saturated = Memory(total: 10 * 4096, pages: inconsistent)
        #expect(saturated.apps == 0 && saturated.fraction == 1)
    }

    @Test func networkRebasesNewAndResetInterfaces() {
        var tracker = NetworkCounter()
        let start = [PBTraffic(index: 3, received: 1_000, sent: 4_000)]
        #expect(tracker.update(start[...], time: 10) == nil)
        let next = [PBTraffic(index: 3, received: 2_000, sent: 7_000),
                    PBTraffic(index: 7, received: 20_000_000_000, sent: 80_000_000)]
        let speed = tracker.update(next[...], time: 12)
        #expect(speed?.incoming == 500 && speed?.outgoing == 1_500)
        let reset = tracker.update(start[...], time: 14)
        #expect(reset?.incoming == 0 && reset?.outgoing == 0)
        #expect(tracker.update(start[...], time: 14) == nil)
        #expect(tracker.update([], time: 16)?.outgoing == 0)
    }

    @Test func temperaturesExcludeSleepingCoresAndUnavailableValues() {
        #expect(Controller.hottest([.nan, -.infinity, 0, -4, 2.2, 1.5, 5.2, 999]) == nil)
        #expect(Controller.hottest([48.5, .nan, 51.75, 37.6]) == 51.75)
        #expect(Controller.hottest([]) == nil)
        #expect(pb_read(nil, "F0Ac").isNaN)
    }

    @Test(arguments: ["Apple M1", "Apple M2 Max", "Apple M3 Pro", "Apple M4 Pro", "Apple M5 Max", "Other"])
    func sensorIdentifiers(_ chip: String) {
        let names = TemperatureKeys(chip: chip)
        #expect(names.cpu.allSatisfy { $0.utf8.count == 4 })
        #expect(names.gpu.allSatisfy { $0.utf8.count == 4 })
        #expect(Set(names.cpu).isDisjoint(with: Set(names.gpu)))
        if chip == "Apple M4 Pro" {
            #expect(Set(["Te06", "Te0T", "Tp0H"]).isSubset(of: names.cpu))
            #expect(Set(["Tg1U", "Tg1k"]).isSubset(of: names.gpu))
        }
    }

    @Test func historyTracksTimeRatherThanNumberOfSamples() {
        var history = History()
        for time in stride(from: 0, through: 120, by: 2) {
            var sample = Reading()
            sample.time = Double(time)
            history.append(sample)
        }
        #expect(history.samples.count == 31)
        #expect(history.samples.first?.time == 60)
        var restarted = Reading()
        restarted.time = 1
        history.append(restarted)
        #expect(history.samples.count == 1)
    }

    @Test func fanSpeedsDistinguishStoppedFromUnavailable() {
        var r = Reading()
        #expect(r.fastestFan == nil)
        r.fans = [Fan(rpm: nil, maximum: nil), Fan(rpm: 0, maximum: 7800)]
        #expect(r.fastestFan == 0)
        #expect(Metric.fans.value(for: r, memoryInGB: false, compact: true) == "—/0")
        r.fans = [Fan(rpm: 2300, maximum: 7800), Fan(rpm: 2620, maximum: 7800)]
        #expect(Metric.fans.value(for: r, memoryInGB: false) == "2300 / 2620 об/мин")
        #expect(Metric.fans.value(for: r, memoryInGB: false, bothFans: false) == "2620 об/мин")
        r.fans = []
        #expect(Metric.fans.value(for: r, memoryInGB: false) == Format.missing)
    }

    @Test func missingMetricsDoNotPretendToBeZero() {
        let empty = Reading()
        for metric in Metric.allCases {
            #expect(metric.value(for: empty, memoryInGB: false) == "—")
        }
        #expect(Format.speed(.infinity) == "—")
        #expect(Format.percent(.nan) == "—")
        #expect(Format.watts(nil) == "—")
    }

    @Test func localUnitsAndRounding() {
        #expect(Format.temperature(53.9) == "54°C")
        #expect(Format.temperature(53.2, compact: true) == "53°")
        #expect(Format.speed(0) == "0 Б/с")
        #expect(Format.speed(999.9) == "1,0 КБ/с")
        #expect(Format.speed(1_750_000) == "1,8 МБ/с")
        #expect(Format.speed(11_000_000, compact: true) == "11МБ")
        #expect(Format.swap(0) == "0 МБ")
        #expect(Format.swap(1024 * 1024 * 512) == "512 МБ")
        #expect(Format.swap(1_073_741_824) == "1,0 ГБ")
        #expect(Format.disk(1_000_000_000_000) == "1,0 ТБ")
        #expect(Format.gigabytes(24 * 1_073_741_824, digits: 0) == "24")
    }
}

@Suite("Menu choices")
struct OptionsTests {
    @Test func defaultsShowBothLoadsBothTemperaturesMemoryAndFans() {
        let prefs = Preferences()
        #expect(prefs.pageCount == 1)
        #expect(prefs.page(0) == [[.cpu, .gpu], [.cpuTemperature, .gpuTemperature], [.memory, .fans]])
        #expect(prefs.page(1).isEmpty)
        #expect(prefs.page(-1).isEmpty)
        #expect(prefs.bothFans && !prefs.memoryInGB && prefs.interval == 2)
    }

    @Test func orderIsStableAndCanBeReset() {
        var prefs = Preferences()
        prefs.move(.cpu, by: -1)
        prefs.move(.fans, by: 1)
        #expect(prefs.selected == Preferences.initial)
        prefs.move(.gpu, by: -1)
        #expect(prefs.selected.first == .gpu)
        prefs.toggle(.gpu)
        #expect(!prefs.selected.contains(.gpu))
        prefs.toggle(.gpu)
        #expect(prefs.selected.last == .gpu)
        prefs.resetSelection()
        #expect(prefs.selected == Preferences.initial)
    }

    @Test func pagesNeverLoseDuplicateOrReorderMetrics() {
        for rows in [true, false] {
            for columns in 1...3 {
                var prefs = Preferences()
                prefs.twoRows = rows
                prefs.columns = columns
                for m in prefs.selected { prefs.toggle(m) }
                #expect(prefs.pageCount == 1 && prefs.page(0).isEmpty)
                for m in Metric.allCases {
                    prefs.toggle(m)
                    var actual: [Metric] = []
                    for index in 0..<prefs.pageCount {
                        let group = prefs.page(index)
                        #expect(group.count <= columns)
                        #expect(group.allSatisfy { $0.count <= prefs.rows })
                        actual += group.flatMap { $0 }
                    }
                    #expect(actual == prefs.selected)
                }
            }
        }
    }

    @Test func rotationMatchesRefreshInterval() {
        var prefs = Preferences()
        for interval in Preferences.intervals {
            prefs.interval = interval
            #expect(prefs.pageSeconds % interval == 0)
            #expect(prefs.pageSeconds >= 6)
        }
    }

    @Test func persistenceAndMigration() throws {
        let name = "PulseBar.Tests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(Preferences(from: defaults) == Preferences())
        var prefs = Preferences()
        prefs.columns = 2
        prefs.interval = 5
        prefs.twoRows = false
        prefs.bothFans = false
        prefs.memoryInGB = true
        prefs.toggle(.cpu)
        prefs.toggle(.outgoing)
        prefs.move(.gpuTemperature, by: 1)
        prefs.save(to: defaults)
        #expect(Preferences(from: defaults) == prefs)
        for m in prefs.selected { prefs.toggle(m) }
        prefs.save(to: defaults)
        #expect(Preferences(from: defaults).selected.isEmpty)
        defaults.set(["columns": 0, "interval": -1, "selected": ["gpu", "foo", "gpu", "memory"]],
                     forKey: "pulse.preferences.v1")
        let read = Preferences(from: defaults)
        #expect(read.columns == 3 && read.interval == 2 && read.bothFans)
        #expect(read.selected == [.gpu, .memory])
    }
}
