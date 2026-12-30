// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CamPreflight",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "CamPreflight", targets: ["CamPreflight"])],
    targets: [
        .target(name: "PreflightCore"),
        .target(name: "CameraKit", dependencies: ["PreflightCore"]),
        .executableTarget(name: "CamPreflight", dependencies: ["CameraKit", "PreflightCore"]),
        .testTarget(name: "PreflightTests", dependencies: ["CameraKit", "PreflightCore"])
    ]
)
