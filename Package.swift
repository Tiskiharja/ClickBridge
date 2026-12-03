// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClickBridge",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ClickBridgeCore", targets: ["ClickBridgeCore"])
    ],
    targets: [
        .target(name: "ClickBridgeCore"),
        .testTarget(name: "ClickBridgeCoreTests", dependencies: ["ClickBridgeCore"])
    ]
)
