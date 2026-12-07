// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "mally_files",
    platforms: [
        .iOS("15.0")
    ],
    products: [
        .library(name: "mally-files", targets: ["mally_files"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "mally_files",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
