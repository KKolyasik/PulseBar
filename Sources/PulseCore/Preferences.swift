import Foundation

package enum Metric: String, CaseIterable, Identifiable, Sendable {
    case cpu, gpu, cpuTemperature, gpuTemperature, memory, fans, power
    case battery, batteryTemperature, incoming, outgoing, freeSpace, swap

    package var id: String { rawValue }

    package var title: String {
        switch self {
        case .cpu: "Загрузка CPU"
        case .gpu: "Загрузка GPU"
        case .cpuTemperature: "Температура CPU"
        case .gpuTemperature: "Температура GPU"
        case .memory: "Оперативная память"
        case .fans: "Вентиляторы"
        case .power: "Мощность системы"
        case .battery: "Заряд батареи"
        case .batteryTemperature: "Температура батареи"
        case .incoming: "Приём данных"
        case .outgoing: "Передача данных"
        case .freeSpace: "Свободно на диске"
        case .swap: "Файл подкачки"
        }
    }

    package var symbol: String {
        switch self {
        case .cpu: "cpu"
        case .gpu: "square.3.layers.3d"
        case .cpuTemperature, .gpuTemperature, .batteryTemperature: "thermometer.medium"
        case .memory: "memorychip"
        case .fans: "fanblades"
        case .power: "bolt.fill"
        case .battery: "battery.100"
        case .incoming: "arrow.down"
        case .outgoing: "arrow.up"
        case .freeSpace: "internaldrive"
        case .swap: "arrow.left.arrow.right"
        }
    }

    package var explanation: String {
        switch self {
        case .cpu: "Средняя загрузка всех ядер за интервал обновления."
        case .gpu: "Текущая загрузка графического процессора по данным драйвера."
        case .cpuTemperature: "Самый горячий из доступных датчиков CPU."
        case .gpuTemperature: "Самый горячий из доступных датчиков GPU."
        case .memory: "Память приложений, ядра и сжатые данные без файлового кэша."
        case .fans: "Порядок значений соответствует вентиляторам 1 и 2 в обзоре. В настройках можно оставить только максимум."
        case .power: "Текущая мощность всего компьютера по данным контроллера."
        case .battery: "Оставшийся заряд аккумулятора."
        case .batteryTemperature: "Температура аккумулятора по данным контроллера."
        case .incoming, .outgoing: "Скорость по Wi-Fi и Ethernet без повторного учёта трафика VPN."
        case .freeSpace: "Доступное место на томе домашней папки. Обновляется раз в минуту."
        case .swap: "Объём подкачки, который macOS использует сейчас."
        }
    }
}

package struct Preferences: Equatable, Sendable {
    package static let initial: [Metric] = [.cpu, .gpu, .cpuTemperature, .gpuTemperature, .memory, .fans]
    package static let intervals = [1, 2, 5, 10]
    private static let key = "pulse.preferences.v1"
    package private(set) var selected = initial
    package var twoRows = true
    package var columns = 3
    package var memoryInGB = false
    package var bothFans = true
    package var interval = 2

    package init() {}

    package init(from defaults: UserDefaults) {
        guard let stored = defaults.dictionary(forKey: Self.key) else { return }
        if let names = stored["selected"] as? [String] {
            selected = []
            for name in names {
                if let metric = Metric(rawValue: name), !selected.contains(metric) { selected.append(metric) }
            }
        }
        twoRows = stored["twoRows"] as? Bool ?? true
        if let n = stored["columns"] as? Int, (1...3).contains(n) { columns = n }
        memoryInGB = stored["memoryInGB"] as? Bool ?? false
        bothFans = stored["bothFans"] as? Bool ?? true
        if let i = stored["interval"] as? Int, Self.intervals.contains(i) { interval = i }
    }

    package func save(to defaults: UserDefaults) {
        defaults.set(["selected": selected.map(\.rawValue), "twoRows": twoRows,
                      "columns": columns, "memoryInGB": memoryInGB, "bothFans": bothFans,
                      "interval": interval], forKey: Self.key)
    }

    package mutating func toggle(_ metric: Metric) {
        if selected.contains(metric) {
            selected.removeAll { $0 == metric }
        } else {
            selected.append(metric)
        }
    }

    package mutating func resetSelection() {
        selected = Self.initial
    }

    package mutating func move(_ metric: Metric, by offset: Int) {
        guard let i = selected.firstIndex(of: metric),
              selected.indices.contains(i + offset) else { return }
        selected.swapAt(i, i + offset)
    }

    package var rows: Int { twoRows && selected.count > 1 ? 2 : 1 }
    package var capacity: Int { rows * min(3, max(1, columns)) }
    package var pageCount: Int { max(1, (selected.count + capacity - 1) / capacity) }
    package var pageSeconds: Int { ((6 + interval - 1) / interval) * interval }

    // Consecutive entries form a column in compact mode. An empty selection
    // keeps the app accessible using its icon.
    package func page(_ index: Int) -> [[Metric]] {
        guard (0..<pageCount).contains(index) else { return [] }
        let slice = selected.dropFirst(index * capacity).prefix(capacity)
        return stride(from: 0, to: slice.count, by: rows).map { i in Array(slice.dropFirst(i).prefix(rows)) }
    }
}
