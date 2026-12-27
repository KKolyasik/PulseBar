// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PulseBar",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "PulseBar", targets: ["PulseBar"])],
    targets: [
        .target(name: "Readout", linkerSettings: [.linkedFramework("IOKit")]),
        .target(name: "PulseCore", dependencies: ["Readout"]),
        .executableTarget(name: "PulseBar", dependencies: ["PulseCore"]),
        .testTarget(name: "PulseCoreTests", dependencies: ["PulseCore", "Readout"]),
        .testTarget(name: "PulseBarTests", dependencies: ["PulseBar", "PulseCore", "Readout"])
    ]
)
