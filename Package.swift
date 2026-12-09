// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ScrollSplit",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "ScrollSplitCore",
            targets: ["ScrollSplitCore"]
        ),
        .executable(
            name: "ScrollSplit",
            targets: ["ScrollSplitApp"]
        )
    ],
    targets: [
        .target(
            name: "ScrollSplitCore",
            linkerSettings: [
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("Foundation")
            ]
        ),
        .executableTarget(
            name: "ScrollSplitApp",
            dependencies: ["ScrollSplitCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "ScrollSplitCoreTests",
            dependencies: ["ScrollSplitCore"]
        )
    ]
)
