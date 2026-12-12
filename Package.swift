// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Seamline",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SeamGeometry"),
        .executableTarget(name: "Seamline", dependencies: ["SeamGeometry"]),
        .testTarget(name: "SeamGeometryTests", dependencies: ["SeamGeometry"])
    ]
)
