import AppKit
import PulseCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate {
    private let monitor = Monitor()
    private let popover = NSPopover()
    private var item: NSStatusItem?
    private var fallback: NSPanel?
    private var displayAsleep = false
    private var systemAsleep = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item = status
        status.autosaveName = "PulseReadings"
        if let button = status.button {
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
            button.imageScaling = .scaleNone
            button.setAccessibilityLabel("Пульс")
            button.setAccessibilityHelp("Открыть мониторинг Mac")
        }

        popover.animates = false
        popover.behavior = .transient
        popover.delegate = self
        popover.contentSize = PanelView.size

        monitor.onPinChange = { [weak self] pinned in
            self?.popover.behavior = pinned ? .applicationDefined : .transient
            self?.fallback?.level = pinned ? .floating : .normal
        }
        monitor.onBarChange = { [weak self] image, hint in
            guard let button = self?.item?.button else { return }
            button.image = image
            button.toolTip = hint
            button.setAccessibilityValue(hint)
        }
        installShortcuts()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(powerChanged), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(powerChanged), name: NSWorkspace.didWakeNotification, object: nil)
        center.addObserver(self, selector: #selector(powerChanged), name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(powerChanged), name: NSWorkspace.screensDidWakeNotification, object: nil)
        monitor.start()
        #if DEBUG
        if CommandLine.arguments.contains("--status-check") {
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                if let button = status.button, let window = button.window {
                    print("Slot", window.frame, "window", window.isVisible, "item", status.isVisible,
                          "button", button.bounds, "image", button.image?.size as Any)
                    print("Right side", window.screen?.auxiliaryTopRightArea as Any)
                    print("Data", button.toolTip ?? "no readings")
                    try? Preview.saveButton(button)
                } else {
                    print("Missing button")
                }
                NSApp.terminate(nil)
            }
        }
        #endif
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        monitor.checkLogin()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let item { NSStatusBar.system.removeStatusItem(item) }
    }

    @objc private func powerChanged(_ message: Notification) {
        let wasSleeping = displayAsleep || systemAsleep
        switch message.name {
        case NSWorkspace.willSleepNotification: systemAsleep = true
        case NSWorkspace.didWakeNotification: systemAsleep = false
        case NSWorkspace.screensDidSleepNotification: displayAsleep = true
        case NSWorkspace.screensDidWakeNotification: displayAsleep = false
        default: return
        }
        if displayAsleep || systemAsleep { monitor.stop() }
        else if wasSleeping { monitor.start(reset: true) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // A second launch from Finder always provides access, including on a
        // crowded menu bar where macOS has hidden the status item.
        if popover.isShown {
            popover.contentViewController?.view.window?.makeKeyAndOrderFront(nil)
        } else if let fallback, fallback.isVisible {
            fallback.makeKeyAndOrderFront(nil)
        } else {
            show(canAnchor ? .overview : .bar)
        }
        return true
    }

    private func installShortcuts() {
        let main = NSMenu()
        let root = NSMenuItem()
        main.addItem(root)
        let menu = NSMenu(title: "Пульс")
        menu.addItem(entry("Настройки…", #selector(showSettings), shortcut: ","))
        menu.addItem(entry("Закрыть", #selector(closePanel), shortcut: "w"))
        menu.addItem(.separator())
        menu.addItem(entry("Завершить Пульс", #selector(quit), shortcut: "q"))
        root.submenu = menu
        NSApp.mainMenu = main
    }

    private func entry(_ title: String, _ action: Selector, shortcut: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: shortcut)
        item.target = self
        return item
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            closePanel()
            let menu = NSMenu()
            menu.addItem(entry("Показатели в строке меню…", #selector(showPicker)))
            menu.addItem(entry("Настройки…", #selector(showSettings), shortcut: ","))
            menu.addItem(.separator())
            menu.addItem(entry("Открыть Мониторинг системы", #selector(systemMonitor)))
            menu.addItem(.separator())
            menu.addItem(entry("Завершить Пульс", #selector(quit), shortcut: "q"))
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.minY + 2), in: sender)
        } else if popover.isShown || fallback?.isVisible == true {
            closePanel()
        } else {
            show(.overview)
        }
    }

    @objc private func showPicker() { show(.bar) }
    @objc private func showSettings() { show(.settings) }
    @objc private func systemMonitor() { openActivityMonitor() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func closePanel() {
        popover.close()
        fallback?.close()
    }

    private var canAnchor: Bool {
        guard let item, item.isVisible, let window = item.button?.window,
              window.isVisible, let screen = window.screen, window.frame.intersects(screen.frame)
        else { return false }
        if let right = screen.auxiliaryTopRightArea, window.frame.minX < right.minX { return false }
        return true
    }

    private func show(_ tab: Tab) {
        monitor.tab = tab
        if popover.isShown || fallback?.isVisible == true { return }
        let content = PanelView(monitor: monitor) { [weak self] in self?.closePanel() }
        let host = NSHostingController(rootView: content)
        host.preferredContentSize = PanelView.size
        if canAnchor, let button = item?.button {
            popover.contentViewController = host
            popover.contentSize = PanelView.size
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
        if !popover.isShown {
            popover.contentViewController = nil
            let panel = NSPanel(contentRect: NSRect(origin: .zero, size: PanelView.size),
                                styleMask: [.titled, .closable], backing: .buffered, defer: false)
            panel.title = "Пульс"
            panel.isReleasedWhenClosed = false
            panel.hidesOnDeactivate = false
            panel.delegate = self
            panel.contentViewController = host
            panel.center()
            panel.level = monitor.pinned ? .floating : .normal
            fallback = panel
            panel.makeKeyAndOrderFront(nil)
        }
        NSApp.activate()
    }

    func popoverShouldClose(_ popover: NSPopover) -> Bool {
        !monitor.pinned
    }

    func popoverDidClose(_ notification: Notification) {
        popover.contentViewController = nil
        monitor.pinned = false
    }

    func windowWillClose(_ notification: Notification) {
        monitor.pinned = false
        fallback = nil
    }
}
