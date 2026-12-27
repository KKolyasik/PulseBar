import ServiceManagement
import SwiftUI
import PulseCore

struct MetricPicker: View {
    @Binding var preferences: Preferences
    let reading: Reading
    let page: Int

    private var unselected: [Metric] {
        Metric.allCases.filter { !preferences.selected.contains($0) }
    }

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(preferences.pageCount > 1 ? "Группа \(page + 1) из \(preferences.pageCount)" : "В строке меню")
                        .font(.system(size: 12, weight: .semibold))
                    let caption = preferences.pageCount > 1
                        ? "Смена раз в \(preferences.pageSeconds) с"
                        : preferences.selected.isEmpty ? "Только значок" : "Выбрано: \(preferences.selected.count)"
                    Text(caption).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(nsImage: BarImage.render(preferences, reading: reading, page: page))
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 222, maxHeight: 22, alignment: .trailing)
                    .foregroundStyle(.primary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 13)
            .frame(height: 51)
            .tile()

            VStack(spacing: 0) {
                ForEach(preferences.selected + unselected) { metric in
                    let index = preferences.selected.firstIndex(of: metric)
                    if metric == unselected.first && !preferences.selected.isEmpty {
                        Divider().padding(.horizontal, 12)
                    }
                    MetricRow(metric: metric, index: index, isLast: metric == preferences.selected.last,
                              reading: reading, preferences: $preferences)
                }
            }
            .tile()
            .animation(.easeInOut(duration: 0.18), value: preferences.selected)
            HStack {
                Text("Нажми на показатель, чтобы выбрать его.")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 6)
                Button("Сбросить") {
                    preferences.resetSelection()
                }
                .buttonStyle(.link)
                .disabled(preferences.selected == Preferences.initial)
                .help("Вернуть исходный набор и порядок показателей.")
            }
            .font(.system(size: 11)).padding(.horizontal, 3)
        }
    }
}

private struct MetricRow: View {
    let metric: Metric
    let index: Int?
    let isLast: Bool
    let reading: Reading
    @Binding var preferences: Preferences
    @State private var hovering = false
    private var selected: Bool { index != nil }

    var body: some View {
        let current = metric.value(for: reading, memoryInGB: preferences.memoryInGB,
                                   bothFans: preferences.bothFans)
        HStack(spacing: 4) {
            Button {
                preferences.toggle(metric)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Palette.teal : Color.secondary.opacity(0.6))
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 16)
                    Image(systemName: metric.symbol)
                        .foregroundStyle(metric.tint)
                        .font(.system(size: 12, weight: .medium))
                        .frame(width: 16)
                    Text(metric.title)
                        .font(.system(size: 12, weight: selected ? .medium : .regular))
                    Spacer(minLength: 0)
                    Text(current).font(.system(size: 11, weight: .medium))
                        .monospacedDigit().foregroundStyle(.secondary)
                }
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel((selected ? "Убрать из строки меню. " : "Добавить в строку меню. ") + metric.title)
            .accessibilityValue(current)
            .help(metric.explanation)
            HStack(spacing: 1) {
                if selected {
                    move(-1).disabled(index == 0)
                    move(1).disabled(isLast)
                }
            }
            .frame(width: 43)
        }
        .lineLimit(1)
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .background(Color.primary.opacity(hovering ? 0.055 : 0), in: RoundedRectangle(cornerRadius: 9))
        .onHover { hovering = $0 }
        .frame(height: 28)
    }

    private func move(_ offset: Int) -> some View {
        let title = offset < 0 ? "Переместить выше" : "Переместить ниже"
        return Button {
            preferences.move(metric, by: offset)
        } label: {
            Image(systemName: offset < 0 ? "chevron.up" : "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 21, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(title).accessibilityLabel(title + ". " + metric.title)
    }
}

struct Options: View {
    @Bindable var monitor: Monitor

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CaptionLabel(text: "Строка меню").padding(.leading, 4)
            VStack(spacing: 0) {
                option("Вид") {
                    Picker("", selection: $monitor.preferences.twoRows) {
                        Text("Одна строка").tag(false)
                        Text("Две строки").tag(true)
                    }
                }
                Divider()
                option("Столбцов") {
                    Picker("", selection: $monitor.preferences.columns) {
                        ForEach(1...3, id: \.self) { Text("\($0)").tag($0) }
                    }
                }
                Divider()
                option("Память") {
                    Picker("", selection: $monitor.preferences.memoryInGB) {
                        Text("Проценты").tag(false)
                        Text("Гигабайты").tag(true)
                    }
                }
                Divider()
                option("Вентиляторы") {
                    Picker("", selection: $monitor.preferences.bothFans) {
                        Text("Раздельно").tag(true)
                        Text("Максимум").tag(false)
                    }
                }
            }
            .padding(.horizontal, 13).tile()
            Text("Если места мало, уменьши число столбцов. Показатели, которые не поместятся, будут сменяться группами.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)

            CaptionLabel(text: "Приложение").padding(.leading, 4).padding(.top, 6)
            VStack(spacing: 0) {
                option("Обновление") {
                    Picker("", selection: $monitor.preferences.interval) {
                        ForEach(Preferences.intervals, id: \.self) { Text("\($0) с").tag($0) }
                    }
                }
                Divider()
                HStack {
                    Text("Запускать при входе в macOS").font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Toggle("Запускать при входе", isOn: Binding(
                        get: { monitor.loginState == .enabled || monitor.loginState == .requiresApproval },
                        set: { monitor.changeLogin($0) }
                    ))
                    .controlSize(.small).toggleStyle(.switch).labelsHidden()
                }
                .frame(height: 45)
                if monitor.loginState == .requiresApproval || monitor.loginError != nil {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(monitor.loginError ?? "Разреши автозапуск в системных настройках.")
                            .lineLimit(2).foregroundStyle(.secondary)
                        Button("Открыть объекты входа") {
                            SMAppService.openSystemSettingsLoginItems()
                        }.buttonStyle(.link)
                    }
                    .font(.system(size: 11)).padding(.bottom, 11)
                }
            }
            .padding(.horizontal, 13).tile()

            HStack {
                Button("Мониторинг системы") {
                    openActivityMonitor()
                }
                .help("Открыть системную утилиту macOS")
                Spacer()
                Button("Завершить Пульс") { NSApp.terminate(nil) }
                    .keyboardShortcut("q", modifiers: .command)
            }
            .padding(.horizontal, 4)
            .padding(.top, 7)
            .controlSize(.regular)
            Spacer(minLength: 0)
        }
        .onAppear { monitor.checkLogin() }
    }

    private func option<C: View>(_ label: String, @ViewBuilder controls: () -> C) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.system(size: 12.5, weight: .medium))
            Spacer(minLength: 0)
            controls().labelsHidden().pickerStyle(.segmented).frame(width: 216).accessibilityLabel(label)
        }
        .frame(height: 45)
    }
}

@MainActor
func openActivityMonitor() {
    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") {
        NSWorkspace.shared.openApplication(at: url, configuration: .init(), completionHandler: nil)
    }
}
