#if DEBUG
import AppKit
import SwiftUI
import PulseCore

/// Development-only rendering of the app's own views, with live local data.
/// Does not capture the user's screen or register a status item.
@MainActor
enum Preview {
    static func saveButton(_ button: NSStatusBarButton) throws {
        let directory = URL(fileURLWithPath: ".local-checks", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let rep = button.bitmapImageRepForCachingDisplay(in: button.bounds) else { return }
        button.cacheDisplay(in: button.bounds, to: rep)
        try rep.representation(using: .png, properties: [:])?.write(
            to: directory.appendingPathComponent("native-button.png"))
    }

    static func capture() async throws {
        let name = "PulseBar.Preview." + UUID().uuidString
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let model = Monitor(defaults: defaults)
        let sampler = Sampler()
        let directory = URL(fileURLWithPath: ".local-checks", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let count = Int(ProcessInfo.processInfo.environment["PULSE_SAMPLES"] ?? "2") ?? 2
        for i in 0..<count {
            if i != 0 { try await Task.sleep(for: .seconds(count == 2 ? 0.55 : 1)) }
            model.accept(await sampler.sample())
        }
        print(model.reading)
        for (style, mode) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            for (i, tab) in Tab.allCases.enumerated() {
                model.tab = tab
                let view = NSHostingView(rootView: PanelView(monitor: model, close: {}))
                let window = NSWindow(contentRect: NSRect(origin: .zero, size: PanelView.size),
                                      styleMask: [.borderless], backing: .buffered, defer: false)
                window.appearance = NSAppearance(named: mode)
                window.isReleasedWhenClosed = false
                window.contentView = view
                window.setContentSize(PanelView.size)
                view.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(90))
                guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
                view.cacheDisplay(in: view.bounds, to: rep)
                let file = directory.appendingPathComponent("panel-\(style)-\(i).png")
                try rep.representation(using: .png, properties: [:])?.write(to: file)
                window.close()
            }
        }
    }
}
#endif
