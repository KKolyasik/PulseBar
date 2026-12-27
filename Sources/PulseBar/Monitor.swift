import AppKit
import Observation
import PulseCore
import ServiceManagement

enum Tab: String, CaseIterable, Identifiable {
    case overview = "Обзор"
    case bar = "Строка меню"
    case settings = "Настройки"
    var id: String { rawValue }
}

@MainActor
@Observable
final class Monitor {
    var tab = Tab.overview
    var pinned = false { didSet { onPinChange?(pinned) } }
    @ObservationIgnored var onPinChange: ((Bool) -> Void)?
    private(set) var reading = Reading()
    private(set) var history = History()
    private(set) var page = 0
    private(set) var loginState = SMAppService.mainApp.status
    private(set) var loginError: String?
    var preferences: Preferences {
        didSet {
            guard preferences != oldValue else { return }
            preferences.save(to: defaults)
            page = 0
            pageChanged = ProcessInfo.processInfo.systemUptime
            if preferences.interval != oldValue.interval, sampling != nil {
                start(waitFirst: true)
            }
            refreshBar()
        }
    }

    private let defaults: UserDefaults
    private let sampler = Sampler()
    @ObservationIgnored private var sampling: Task<Void, Never>?
    @ObservationIgnored private var pageChanged = ProcessInfo.processInfo.systemUptime
    @ObservationIgnored var onBarChange: ((NSImage, String) -> Void)?
    @ObservationIgnored private var previousBarKey = ""
    @ObservationIgnored private var lastPreferences: Preferences?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        preferences = Preferences(from: defaults)
    }

    func start(reset: Bool = false, waitFirst: Bool = false) {
        sampling?.cancel()
        let delay = preferences.interval
        sampling = Task { [weak self, sampler] in
            if reset {
                await sampler.reset()
                self?.history = History()
            }
            var warmup = !waitFirst
            if waitFirst { try? await Task.sleep(for: .seconds(delay)) }
            while !Task.isCancelled {
                let reading = await sampler.sample()
                guard !Task.isCancelled, let self else { break }
                accept(reading)
                let duration: Duration = warmup ? .milliseconds(520) : .seconds(delay)
                warmup = false
                try? await Task.sleep(for: duration, tolerance: .milliseconds(100))
            }
        }
    }

    func stop() {
        sampling?.cancel()
        sampling = nil
    }

    func accept(_ value: Reading) {
        reading = value
        history.append(value)
        if preferences.pageCount > 1 && value.time - pageChanged >= Double(preferences.pageSeconds) {
            pageChanged = value.time
            page = (page + 1) % preferences.pageCount
        }
        refreshBar()
    }

    private func refreshBar() {
        let current = preferences.page(page).flatMap { $0 }
        let information = current.map { metric in
            let value = metric.value(for: reading, memoryInGB: preferences.memoryInGB,
                                     bothFans: preferences.bothFans)
            return metric.title + "  " + value
        }.joined(separator: "\n")
        let key = String(page) + information
        guard previousBarKey != key || preferences != lastPreferences else { return }
        previousBarKey = key
        lastPreferences = preferences
        let image = BarImage.render(preferences, reading: reading, page: page)
        let hint = information.isEmpty ? "Пульс" : "Пульс\n" + information
        onBarChange?(image, hint)
    }

    func checkLogin() {
        loginState = SMAppService.mainApp.status
    }

    func changeLogin(_ enabled: Bool) {
        loginError = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            loginError = "Не удалось изменить автозапуск. " + error.localizedDescription
        }
        checkLogin()
    }
}
