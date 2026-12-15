// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "mally_lock",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "mally-lock", targets: ["mally_lock"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "mally_lock",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
