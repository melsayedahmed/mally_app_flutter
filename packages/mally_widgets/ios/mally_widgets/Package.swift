// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "mally_widgets",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "mally-widgets", targets: ["mally_widgets"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "mally_widgets",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
