// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Blumey",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GraditarKit", targets: ["GraditarKit"]),
        .library(name: "GradientRenderer", targets: ["GradientRenderer"]),
        .executable(name: "BlumeyApp", targets: ["BlumeyApp"]),
        .executable(name: "blumey-render", targets: ["blumey-render"]),
        .executable(name: "blumey-icon", targets: ["blumey-icon"]),
        .library(name: "BlumeySaver", type: .dynamic, targets: ["BlumeySaver"]),
    ],
    targets: [
        .target(name: "GraditarKit"),
        .target(name: "GradientRenderer", dependencies: ["GraditarKit"]),
        .target(name: "BlumeyShared", dependencies: ["GradientRenderer"]),
        .executableTarget(name: "BlumeyApp", dependencies: ["BlumeyShared", "GradientRenderer"]),
        .target(name: "BlumeySaver", dependencies: ["BlumeyShared", "GradientRenderer"]),
        .executableTarget(name: "blumey-render", dependencies: ["GradientRenderer"]),
        .executableTarget(name: "blumey-icon", dependencies: ["GradientRenderer"]),
        .testTarget(name: "GraditarKitTests", dependencies: ["GraditarKit"]),
        .testTarget(name: "GradientRendererTests", dependencies: ["GradientRenderer"]),
        .testTarget(name: "BlumeyAppTests", dependencies: ["BlumeyApp"]),
        .testTarget(name: "BlumeySaverTests", dependencies: ["BlumeySaver"]),
    ]
)
