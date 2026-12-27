import Foundation

package enum Format {
    package static let missing = "—"
    package static let gibibyte = 1_073_741_824.0

    package static func decimal(_ value: Double, digits: Int = 1) -> String {
        guard value.isFinite else { return missing }
        return String(format: "%.*f", digits, value).replacingOccurrences(of: ".", with: ",")
    }

    package static func percent(_ value: Double?) -> String {
        guard let value, value.isFinite else { return missing }
        return "\(Int(value.rounded()))%"
    }

    package static func temperature(_ value: Double?, compact: Bool = false) -> String {
        guard let value, value.isFinite else { return missing }
        return "\(Int(value.rounded()))°" + (compact ? "" : "C")
    }

    package static func rpm(_ value: Double?) -> String {
        guard let value, value.isFinite else { return missing }
        return "\(Int(value.rounded()))"
    }

    package static func gigabytes(_ bytes: UInt64, digits: Int = 1) -> String {
        decimal(Double(bytes) / gibibyte, digits: digits)
    }

    package static func disk(_ bytes: UInt64, compact: Bool = false) -> String {
        let gb = Double(bytes) / 1_000_000_000
        let tb = gb >= 999.5
        let number = decimal(tb ? gb / 1000 : gb, digits: tb || gb < 10 ? 1 : 0)
        return number + (compact ? "" : " ") + (tb ? "ТБ" : "ГБ")
    }

    package static func speed(_ bytes: Double?, compact: Bool = false) -> String {
        guard let bytes, bytes >= 0, bytes.isFinite else { return missing }
        let units = ["Б", "КБ", "МБ", "ГБ", "ТБ"]
        var value = bytes
        var unit = 0
        while value >= 999.5 && unit < units.count - 1 {
            value /= 1000
            unit += 1
        }
        let number = decimal(value, digits: value < 9.95 && unit > 0 ? 1 : 0)
        return number + (compact ? units[unit] : " " + units[unit] + "/с")
    }

    package static func watts(_ value: Double?, compact: Bool = false) -> String {
        guard let value, value.isFinite else { return missing }
        return decimal(value, digits: value >= 99.95 ? 0 : 1) + (compact ? "Вт" : " Вт")
    }

    package static func swap(_ bytes: UInt64?, compact: Bool = false) -> String {
        guard let bytes else { return missing }
        let space = compact ? "" : " "
        if bytes < 1_073_741_824 {
            return decimal(Double(bytes) / 1_048_576, digits: 0) + space + "МБ"
        }
        return gigabytes(bytes, digits: bytes < 107_374_182_400 ? 1 : 0) + space + "ГБ"
    }
}

extension Metric {
    package func value(for reading: Reading, memoryInGB: Bool, bothFans: Bool = true, compact: Bool = false) -> String {
        switch self {
        case .cpu: return Format.percent(reading.cpu)
        case .gpu: return Format.percent(reading.gpu)
        case .memory:
            guard let ram = reading.memory else { return Format.missing }
            if memoryInGB {
                return Format.gigabytes(ram.used, digits: ram.used > 107_374_182_400 ? 0 : 1)
                    + (compact ? "ГБ" : " ГБ")
            }
            return Format.percent(100 * ram.fraction)
        case .cpuTemperature: return Format.temperature(reading.cpuTemperature, compact: compact)
        case .gpuTemperature: return Format.temperature(reading.gpuTemperature, compact: compact)
        case .batteryTemperature: return Format.temperature(reading.batteryTemperature, compact: compact)
        case .battery: return Format.percent(reading.battery?.percent)
        case .power: return Format.watts(reading.power, compact: compact)
        case .incoming: return Format.speed(reading.network?.incoming, compact: compact)
        case .outgoing: return Format.speed(reading.network?.outgoing, compact: compact)
        case .fans:
            guard let fastest = reading.fastestFan else { return Format.missing }
            if bothFans, let fans = reading.fans, fans.count > 1 {
                let speeds = fans.prefix(2).map { Format.rpm($0.rpm) }
                return speeds.joined(separator: compact ? "/" : " / ") + (compact ? "" : " об/мин")
            }
            return Format.rpm(fastest) + (compact ? "" : " об/мин")
        case .freeSpace: return reading.freeSpace.map { Format.disk($0, compact: compact) } ?? Format.missing
        case .swap: return Format.swap(reading.swap, compact: compact)
        }
    }
}
