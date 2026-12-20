// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ZintroWidgetKit",
    platforms: [
        // The UIKit target needs iOS 15 for keyboardLayoutGuide; the core
        // target also builds on macOS so its tests run without a simulator.
        .iOS(.v15),
        .macOS(.v13),
    ],
    products: [
        .library(name: "ZintroWidgetCore", targets: ["ZintroWidgetCore"]),
        .library(name: "ZintroWidgetKit", targets: ["ZintroWidgetKit"]),
    ],
    targets: [
        .target(name: "ZintroWidgetCore"),
        .target(name: "ZintroWidgetKit", dependencies: ["ZintroWidgetCore"]),
        .testTarget(name: "ZintroWidgetCoreTests", dependencies: ["ZintroWidgetCore"]),
        .testTarget(name: "ZintroWidgetKitTests", dependencies: ["ZintroWidgetKit"]),
    ]
)
