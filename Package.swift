// swift-tools-version: 5.9
import Foundation
import PackageDescription

func bridgeExecutable(_ target: String) -> Target {
    let plist = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Sources/\(target)/Info.plist").path
    return .executableTarget(
        name: target,
        dependencies: ["ClickBridgeCore"],
        exclude: ["Info.plist"],
        linkerSettings: [
            .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT",
                          "-Xlinker", "__info_plist", "-Xlinker", plist])
        ]
    )
}

let package = Package(
    name: "ClickBridge",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ClickBridgeCore", targets: ["ClickBridgeCore"]),
        .executable(name: "clickbridge-diagnostic", targets: ["ClickBridgeCLI"]),
        .executable(name: "clickbridge-app", targets: ["ClickBridgeApp"])
    ],
    targets: [
        .target(name: "ClickBridgeCore"),
        bridgeExecutable("ClickBridgeCLI"),
        bridgeExecutable("ClickBridgeApp"),
        .testTarget(name: "ClickBridgeCoreTests", dependencies: ["ClickBridgeCore"]),
        .testTarget(name: "ClickBridgeAppTests", dependencies: ["ClickBridgeApp"])
    ]
)
