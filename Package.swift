// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ZintroSDK",
    platforms: [
        .iOS(.v15),
        .macOS(.v13),
    ],
    products: [
        .library(name: "ZintroWidgetCore", targets: ["ZintroWidgetCore"]),
        .library(name: "ZintroWidgetKit", targets: ["ZintroWidgetKit"]),
    ],
    targets: [
        .target(name: "ZintroWidgetCore", path: "ios/Sources/ZintroWidgetCore"),
        .target(
            name: "ZintroWidgetKit",
            dependencies: ["ZintroWidgetCore"],
            path: "ios/Sources/ZintroWidgetKit"
        ),
        .testTarget(
            name: "ZintroWidgetCoreTests",
            dependencies: ["ZintroWidgetCore"],
            path: "ios/Tests/ZintroWidgetCoreTests"
        ),
        .testTarget(
            name: "ZintroWidgetKitTests",
            dependencies: ["ZintroWidgetKit"],
            path: "ios/Tests/ZintroWidgetKitTests"
        ),
    ]
)
