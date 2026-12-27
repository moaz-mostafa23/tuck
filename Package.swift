// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Tuck",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "TuckCore"),
        .executableTarget(
            name: "Tuck",
            dependencies: ["TuckCore"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "TuckCoreTests", dependencies: ["TuckCore"]),
        .testTarget(name: "TuckTests", dependencies: ["Tuck"], swiftSettings: [.defaultIsolation(MainActor.self)]),
    ]
)
