import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
#if DEBUG
if CommandLine.arguments.contains("--preview") {
    app.finishLaunching()
    Task {
        do { try await Preview.capture() }
        catch { print(error); exit(1) }
        exit(0)
    }
    app.run()
}
#endif
let delegate = AppDelegate()
app.delegate = delegate
app.run()
