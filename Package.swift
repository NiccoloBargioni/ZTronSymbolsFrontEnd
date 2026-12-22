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
    ],
    targets: [
        .target(
            name: "ZTronSymbolsFrontEnt",
            dependencies: [
                .product(name: "ZTronObservation", package: "ZTronObservation"),
                .product(name: "ZTronTheme", package: "ZTronTheme"),
                .product(name: "ZTronSymbolsClassifier", package: "ZTronSymbolsClassifer"),
            ],
            swiftSettings: [
                // Not Swift 6 mode: it makes the closures in a view's body check that they run on the main thread. SwiftUI may run them elsewhere
                // while it animates, and since iOS 18 a failed check ends the app. Data races are still looked for at compile time.
                .swiftLanguageMode(.v5),
                .enableExperimentalFeature("StrictConcurrency=complete"),
            ]
        ),
        .testTarget(
            name: "ZTronSymbolsFrontEntTests",
            dependencies: [
                "ZTronSymbolsFrontEnt",
                .product(name: "ZTronObservation", package: "ZTronObservation"),
                .product(name: "ZTronSymbolsClassifier", package: "ZTronSymbolsClassifer"),
            ]
        ),
    ]
)
