// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mach",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "MachKit"),
        .executableTarget(
            name: "Mach",
            dependencies: ["MachKit"]
        ),
        .testTarget(
            name: "MachKitTests",
            dependencies: ["MachKit"]
        ),
    ]
)
