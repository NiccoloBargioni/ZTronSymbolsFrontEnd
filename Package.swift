// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ZTronSymbolsFrontEnt",
    platforms: [.iOS(.v15)],
    products: [
        .library(
            name: "ZTronSymbolsFrontEnt",
            targets: ["ZTronSymbolsFrontEnt"]),
    ],
    dependencies: [
        .package(url: "https://github.com/NiccoloBargioni/ZTronObservation", branch: "main"),
        .package(url: "https://github.com/NiccoloBargioni/ZTronTheme", branch: "main"),
        // The repository's name lacks an "i"; its product's name does not.
        .package(url: "https://github.com/NiccoloBargioni/ZTronSymbolsClassifer", branch: "main"),
        .package(url: "https://github.com/NickTheFreak97/swift-ui-autograph", branch: "main"),
    ],
    targets: [
        .target(
            name: "ZTronSymbolsFrontEnt",
            dependencies: [
                .product(name: "ZTronObservation", package: "ZTronObservation"),
                .product(name: "ZTronTheme", package: "ZTronTheme"),
                .product(name: "ZTronSymbolsClassifier", package: "ZTronSymbolsClassifer"),
                .product(name: "Autograph", package: "swift-ui-autograph"),
            ]
        ),
        .testTarget(
            name: "ZTronSymbolsFrontEntTests",
            dependencies: ["ZTronSymbolsFrontEnt"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
