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
    ],
    targets: [
        .target(name: "GraditarKit"),
        .target(name: "GradientRenderer", dependencies: ["GraditarKit"]),
        .executableTarget(name: "BlumeyApp", dependencies: ["GradientRenderer"]),
        .executableTarget(name: "blumey-render", dependencies: ["GradientRenderer"]),
        .testTarget(name: "GraditarKitTests", dependencies: ["GraditarKit"]),
        .testTarget(name: "GradientRendererTests", dependencies: ["GradientRenderer"]),
        .testTarget(name: "BlumeyAppTests", dependencies: ["BlumeyApp"]),
    ]
)
