import SwiftUI
import PulseCore

struct PanelView: View {
    static let size = NSSize(width: 390, height: 570)
    @Bindable var monitor: Monitor
    var close: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                PulseMark()
                VStack(alignment: .leading, spacing: 1) {
                    Text("Пульс").font(.system(size: 17, weight: .bold, design: .rounded))
                    Text(Machine.chip + " · " + Format.gigabytes(Machine.ram, digits: 0) + " ГБ")
                        .foregroundStyle(.secondary).font(.system(size: 11.5, weight: .medium))
                }
                Spacer()
                CircleAction(symbol: monitor.pinned ? "pin.fill" : "pin",
                             label: monitor.pinned ? "Открепить окно" : "Оставлять окно открытым",
                             active: monitor.pinned) { monitor.pinned.toggle() }
                CircleAction(symbol: "xmark", label: "Закрыть окно") { close() }
            }
            .padding(.horizontal, 2)
            Picker("Раздел", selection: $monitor.tab) {
                ForEach(Tab.allCases) { tab in Text(tab.rawValue).tag(tab) }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .controlSize(.regular)

            TabContent(monitor: monitor)
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, 15)
        .padding(.top, 16)
        .padding(.bottom, 13)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .top)
        .background(Palette.surface.opacity(0.80))
        .tint(Palette.teal)
        .environment(\.locale, Locale(identifier: "ru_RU"))
        .onExitCommand(perform: close)
    }
}

// Keep the header and segmented controls out of the live-data update path.
private struct TabContent: View {
    @Bindable var monitor: Monitor

    var body: some View {
        switch monitor.tab {
        case .overview:
            Overview(reading: monitor.reading, history: monitor.history, interval: monitor.preferences.interval)
        case .bar:
            MetricPicker(preferences: $monitor.preferences, reading: monitor.reading, page: monitor.page)
        case .settings:
            Options(monitor: monitor)
        }
    }
}
