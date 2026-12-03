// swift-tools-version: 5.9
import Foundation
import PackageDescription

let diagnosticInfoPlist = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .appendingPathComponent("Sources/ClickBridgeCLI/Info.plist").path

let package = Package(
    name: "ClickBridge",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "ClickBridgeCore", targets: ["ClickBridgeCore"]),
        .executable(name: "clickbridge-diagnostic", targets: ["ClickBridgeCLI"])
    ],
    targets: [
        .target(name: "ClickBridgeCore"),
        .executableTarget(
            name: "ClickBridgeCLI",
            dependencies: ["ClickBridgeCore"],
            exclude: ["Info.plist"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT",
                              "-Xlinker", "__info_plist", "-Xlinker", diagnosticInfoPlist])
            ]
        ),
        .testTarget(name: "ClickBridgeCoreTests", dependencies: ["ClickBridgeCore"])
    ]
)
