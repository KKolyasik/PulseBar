import SwiftUI
import PulseCore

struct Overview: View {
    let reading: Reading
    let history: History
    let interval: Int

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                LoadTile(metric: .cpu, reading: reading, history: history)
                LoadTile(metric: .gpu, reading: reading, history: history)
            }
            MemoryTile(memory: reading.memory)
            FansTile(fans: reading.fans)
            OtherReadings(reading: reading)
            HStack(spacing: 5) {
                Image(systemName: "chart.xyaxis.line")
                Text("Графики за 1 мин")
                Spacer()
                Image(systemName: "arrow.clockwise")
                Text("Интервал \(interval) с")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .padding(.top, 2)
        }
    }
}

private struct MemoryTile: View {
    let memory: Memory?

    var body: some View {
        VStack(spacing: 11) {
            HStack(spacing: 6) {
                Image(systemName: Metric.memory.symbol)
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(Palette.blue)
                Text("Память").font(.system(size: 13, weight: .semibold))
                Spacer()
                if let ram = memory {
                    Text("\(Format.gigabytes(ram.used)) из \(Format.gigabytes(ram.total, digits: 0)) ГБ")
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                    Text(Format.percent(100 * ram.fraction))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .padding(.leading, 2)
                } else {
                    Text("Нет данных").foregroundStyle(.secondary)
                }
            }

            if let ram = memory {
                GeometryReader { geometry in
                    let ratio = geometry.size.width / CGFloat(max(1, ram.total))
                    HStack(spacing: 0) {
                        Palette.blue.frame(width: CGFloat(ram.apps) * ratio)
                        Palette.teal.frame(width: CGFloat(ram.wired) * ratio)
                        Palette.violet.frame(width: CGFloat(ram.compressed) * ratio)
                        Spacer(minLength: 0)
                    }
                }
                .frame(height: 8)
                .background(Color.secondary.opacity(0.15))
                .clipShape(Capsule())
                .accessibilityHidden(true)
                HStack(spacing: 2) {
                    item("Приложения", bytes: ram.apps, color: Palette.blue)
                    Spacer(minLength: 2)
                    item("Резерв", bytes: ram.wired, color: Palette.teal)
                        .help("Зарезервированная память, необходимая для работы macOS.")
                    Spacer(minLength: 2)
                    item("Сжато", bytes: ram.compressed, color: Palette.violet)
                }
            }
        }
        .lineLimit(1)
        .monospacedDigit()
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity)
        .tile()
        .help(Metric.memory.explanation)
    }

    private func item(_ label: String, bytes: UInt64, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(label).foregroundStyle(.secondary)
            Text(Format.gigabytes(bytes)).fontWeight(.medium)
        }
        .font(.system(size: 11))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label + " " + Format.gigabytes(bytes) + " ГБ")
    }
}

private struct FansTile: View {
    let fans: [Fan]?

    private func fanView(index: Int, fan: Fan, count: Int) -> some View {
        let level = min(1, (fan.rpm ?? 0) / max(1, fan.maximum ?? 1))
        let running = (fan.rpm ?? 0) > 0
        return HStack(spacing: 10) {
            ZStack {
                Circle().stroke(Color.secondary.opacity(0.18), lineWidth: 2)
                if fan.maximum != nil {
                    Circle().trim(from: 0, to: level)
                        .stroke(Palette.teal, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                Image(systemName: running ? "fanblades.fill" : "fanblades")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(running ? Palette.teal : Color.secondary)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(count > 1 ? "Вентилятор \(index + 1)" : "Вентилятор")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(Format.rpm(fan.rpm)).font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("об/мин").font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .help(fan.maximum.map { "Максимум \(Format.rpm($0)) об/мин" } ?? Metric.fans.explanation)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        HStack(spacing: 14) {
            if let fans, !fans.isEmpty {
                ForEach(Array(fans.prefix(2).enumerated()), id: \.offset) { index, fan in
                    if index != 0 { Divider().frame(height: 32) }
                    fanView(index: index, fan: fan, count: fans.count)
                }
            } else {
                Image(systemName: "fanblades").foregroundStyle(.secondary)
                Text("Вентиляторы").fontWeight(.medium)
                Spacer()
                Text(fans == nil ? "Нет данных" : "Не установлены").foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .monospacedDigit()
        .padding(.horizontal, 15)
        .frame(height: 62)
        .tile()
    }
}

private struct OtherReadings: View {
    let reading: Reading

    private var batteryDescription: String {
        guard let battery = reading.battery else { return "Нет данных о батарее" }
        let state = battery.charging ? "Заряжается" : battery.connected ? "Подключено питание" : "Работа от батареи"
        return state + (battery.cycles.map { " · Циклов зарядки: \($0)" } ?? "")
    }

    private var batterySymbol: String {
        guard let battery = reading.battery else { return "battery.0" }
        if battery.charging { return "battery.100.bolt" }
        let rounded = max(0, min(100, Int((battery.percent / 25).rounded()) * 25))
        return "battery.\(rounded)"
    }

    private func label(_ text: String, _ icon: String, _ tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(tint).frame(width: 19)
            Text(text).font(.system(size: 12, weight: .medium))
        }
    }

    private func value(_ metric: Metric) -> Text {
        Text(metric.value(for: reading, memoryInGB: false))
            .font(.system(size: 12, weight: .semibold, design: .rounded))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                label("Батарея", batterySymbol, Palette.green)
                value(.battery)
                value(.batteryTemperature).foregroundStyle(.secondary)
                Spacer(minLength: 3)
                label("Система", "bolt.fill", Palette.amber)
                value(.power).help(Metric.power.explanation)
            }
            .help(batteryDescription)
            .frame(height: 39)
            Divider()
            HStack(spacing: 5) {
                label("Сеть", "network", Palette.blue)
                Spacer(minLength: 4)
                Image(systemName: "arrow.down").foregroundStyle(Palette.teal).fontWeight(.semibold)
                value(.incoming)
                Spacer(minLength: 5)
                Image(systemName: "arrow.up").foregroundStyle(Palette.violet).fontWeight(.semibold)
                value(.outgoing)
            }
            .help(Metric.incoming.explanation)
            .frame(height: 39)
            Divider()
            HStack(spacing: 6) {
                label("Свободно", "internaldrive", .secondary)
                value(.freeSpace).help(Metric.freeSpace.explanation)
                Spacer(minLength: 3)
                Text("Подкачка").font(.system(size: 12)).foregroundStyle(.secondary)
                value(.swap).help(Metric.swap.explanation)
            }
            .frame(height: 39)
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.85)
        .padding(.horizontal, 13)
        .padding(.vertical, 1)
        .tile()
    }
}
