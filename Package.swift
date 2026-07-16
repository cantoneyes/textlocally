// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "textlocally",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "textlocally", targets: ["textlocally"])
    ],
    targets: [
        .executableTarget(
            name: "textlocally",
            path: "Sources"
        )
    ]
)
