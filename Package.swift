// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NetSpeed",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "NetSpeedKit"),
        .executableTarget(
            name: "NetSpeed",
            dependencies: ["NetSpeedKit"]
        ),
        .testTarget(
            name: "NetSpeedKitTests",
            dependencies: ["NetSpeedKit"]
        ),
    ]
)
