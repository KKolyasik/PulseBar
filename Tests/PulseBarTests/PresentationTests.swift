import AppKit
import Foundation
import Readout
import Testing
@testable import PulseCore
@testable import PulseBar

@Suite("Status item")
@MainActor
struct PresentationTests {
    private func readings(busy: Bool) -> Reading {
        var r = Reading()
        r.cpu = busy ? 100 : 0
        r.gpu = busy ? 100 : 0
        r.cpuTemperature = busy ? 105 : 50
        r.gpuTemperature = busy ? 100 : 49
        r.battery = Battery(percent: 100, connected: false, charging: false, cycles: 84)
        r.batteryTemperature = 30
        r.fans = [Fan(rpm: busy ? 7826 : 0, maximum: 7826), Fan(rpm: busy ? 7621 : 0, maximum: 7826)]
        r.memory = Memory(total: 24 << 30, pages: PBPages(
            anonymous: busy ? 1_572_864 : 100_000, purgeable: 0, wired: 0, compressed: 0, pageSize: 16_384))
        r.swap = busy ? 1_072_000_000 : 0
        r.power = busy ? 125 : 8
        r.freeSpace = busy ? 1_017_000_000_000 : 70_000_000_000
        r.network = Bandwidth(incoming: busy ? 850_000_000 : 0, outgoing: busy ? 196_000 : 0)
        return r
    }

    @Test func allPagesHaveStableRetinaDimensions() throws {
        _ = NSApplication.shared
        for compact in [true, false] {
            for count in 1...3 {
                var p = Preferences()
                p.twoRows = compact
                p.columns = count
                p.memoryInGB = true
                for m in Metric.allCases where !p.selected.contains(m) { p.toggle(m) }
                let base = BarImage.render(p, reading: readings(busy: false), page: 0)
                #expect(base.size.width < 290)
                for page in 0..<p.pageCount {
                    for r in [Reading(), readings(busy: true), readings(busy: false)] {
                        let image = BarImage.render(p, reading: r, page: page)
                        #expect(image.isTemplate)
                        #expect(image.size == base.size)
                        let pixels = try #require(image.representations.first as? NSBitmapImageRep)
                        #expect(pixels.pixelsHigh == 44)
                        #expect(pixels.pixelsWide == Int(base.size.width * 2))
                        let data = try #require(pixels.bitmapData)
                        let bytes = UnsafeBufferPointer(start: data, count: pixels.bytesPerRow * pixels.pixelsHigh)
                        #expect(bytes.contains { $0 != 0 })
                    }
                }
            }
        }
    }

    @Test func emptySelectionKeepsTheIconAccessible() {
        _ = NSApplication.shared
        var p = Preferences()
        for m in p.selected { p.toggle(m) }
        let image = BarImage.render(p, reading: Reading(), page: 0)
        #expect(image.isTemplate && image.size == NSSize(width: 20, height: 22))
    }

    @Test func unchangedValuesDoNotTriggerRedrawsAndPageChangesDo() throws {
        let domain = "PulseBar.RenderTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let monitor = Monitor(defaults: defaults)
        var hints: [String] = []
        monitor.onBarChange = { _, hint in hints.append(hint) }
        var r = readings(busy: false)
        monitor.accept(r)
        r.time += 2
        r.power = 19
        monitor.accept(r)
        #expect(hints.count == 1)
        #expect(hints[0].contains("0 / 0 об/мин"))
        monitor.preferences.columns = 1
        #expect(hints.count == 2 && hints[1].contains("Загрузка CPU"))
        r.time += 7
        monitor.accept(r)
        #expect(monitor.page == 1)
        #expect(hints.count == 3 && hints[2].contains("Температура CPU"))
        monitor.preferences.columns = 3
        #expect(monitor.page == 0)
    }
}
