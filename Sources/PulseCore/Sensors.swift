import Foundation
import Readout

// Keys are model-dependent. In particular, some Mac16,8 keys differ
// from those on the base M4. See README for sources and limitations.
struct TemperatureKeys {
    let cpu: [String]
    let gpu: [String]

    init(chip: String) {
        func group(_ prefix: String, _ suffixes: String) -> [String] {
            suffixes.map { prefix + String($0) }
        }
        switch chip.split(separator: " ").dropFirst().first {
        case "M1":
            cpu = group("Tp0", "19T5DHLPXb")
            gpu = group("Tg0", "5DLT")
        case "M2":
            cpu = group("Tp1", "htpl") + group("Tp0", "159DXbfj")
            gpu = group("Tg0", "fj")
        case "M3":
            cpu = group("Te0", "5LPS") + group("Tf0", "49ABDE") + group("Tf4", "49ABDE")
            gpu = group("Tf1", "489A") + group("Tf2", "489A")
        case "M4":
            cpu = group("Te0", "56ST9H") + group("Tp0", "159DHVXYbei")
            gpu = group("Tg0", "GHKLdejk") + group("Tg1", "Uk")
        case "M5":
            cpu = group("Tp0", "048CGKORUXadgjmpuy")
            gpu = group("Tg0", "UXdgj") + group("Tg1", "Ycg")
        default:
            cpu = ["TC0D", "TC0P", "TC0E", "TC0F"]
            gpu = ["TG0D", "TG0P", "TG0E"]
        }
    }
}

final class Controller {
    private let connection = pb_open()
    private let keys: TemperatureKeys
    private var fanLimits: [Double?]?

    init(chip: String) { keys = TemperatureKeys(chip: chip) }
    deinit { pb_close(connection) }

    private func number(_ key: String, in range: ClosedRange<Double>) -> Double? {
        let value = pb_read(connection, key)
        return range.contains(value) ? value : nil
    }

    // Sleeping performance cores can return 0, 1.5, 2.2 or negative sentinels.
    static func hottest(_ readings: [Double]) -> Double? {
        readings.filter { (10...130).contains($0) }.max()
    }

    func populate(_ reading: inout Reading) {
        guard let connection else { return }
        reading.cpuTemperature = Self.hottest(keys.cpu.map { pb_read(connection, $0) })
        reading.gpuTemperature = Self.hottest(keys.gpu.map { pb_read(connection, $0) })
        reading.batteryTemperature = number("TB0T", in: 1...90) ?? number("TB1T", in: 1...90)
        reading.power = number("PSTR", in: 0.01...500)
        if fanLimits == nil, let count = number("FNum", in: 0...8) {
            fanLimits = (0..<Int(count)).map { number("F\($0)Mx", in: 100...30_000) }
        }
        reading.fans = fanLimits?.enumerated().map { index, limit in
            Fan(rpm: number("F\(index)Ac", in: 0...30_000), maximum: limit)
        }
    }
}
