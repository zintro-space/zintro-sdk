// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ZintroWidgetPlugin",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "ZintroWidgetPlugin", targets: ["ZintroWidgetPlugin"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ionic-team/capacitor.git", exact: "9.2.0"),
        // Sibling package in this repository. A published plugin would pin the
        // ZintroWidgetKit package by URL/version instead.
        .package(path: "../ios"),
    ],
    targets: [
        .target(
            name: "ZintroWidgetPlugin",
            dependencies: [
                .product(name: "Capacitor", package: "capacitor"),
                .product(name: "ZintroWidgetKit", package: "ios"),
            ],
            path: "ios/Sources/ZintroWidgetPlugin"
        ),
    ],
    swiftLanguageModes: [.v5]
)
