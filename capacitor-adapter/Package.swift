// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ZintroSpaceCapacitorWidget",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "ZintroSpaceCapacitorWidget", targets: ["ZintroWidgetPlugin"]),
    ],
    dependencies: [
        .package(url: "https://github.com/ionic-team/capacitor.git", exact: "9.2.0"),
        .package(url: "https://github.com/zintro-space/zintro-sdk.git", from: "1.1.4"),
    ],
    targets: [
        .target(
            name: "ZintroWidgetPlugin",
            dependencies: [
                .product(name: "Capacitor", package: "capacitor"),
                .product(name: "ZintroWidgetKit", package: "zintro-sdk"),
            ],
            path: "ios/Sources/ZintroWidgetPlugin"
        ),
    ],
    swiftLanguageModes: [.v5]
)
