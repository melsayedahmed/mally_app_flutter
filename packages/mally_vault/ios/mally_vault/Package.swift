// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "mally_vault",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "mally-vault", targets: ["mally_vault"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "mally_vault",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
