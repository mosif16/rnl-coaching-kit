// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CoachingKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "CoachingKit",
            targets: ["CoachingKit"]
        )
    ],
    targets: [
        .target(
            name: "CoachingKit"
        ),
        .testTarget(
            name: "CoachingKitTests",
            dependencies: ["CoachingKit"]
        )
    ]
)
