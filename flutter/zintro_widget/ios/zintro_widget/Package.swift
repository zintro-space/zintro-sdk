// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "zintro_widget",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "zintro-widget", targets: ["zintro_widget"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/zintro-space/zintro-sdk.git", from: "1.0.7")
    ],
    targets: [
        .target(
            name: "zintro_widget",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "ZintroWidgetKit", package: "zintro-sdk")
            ]
        )
    ]
)
