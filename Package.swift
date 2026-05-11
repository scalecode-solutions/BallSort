// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BallSort",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
    ],
    products: [
        .library(name: "BallSortKit", targets: ["BallSortKit"]),
        .library(name: "BallSortUI", targets: ["BallSortUI"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/scalecode-solutions/scalecode-metal-plugin.git",
            from: "1.0.1"
        ),
    ],
    targets: [
        .target(
            name: "BallSortKit",
            path: "Sources/BallSortKit",
            resources: [
                .process("Levels/Resources"),
            ]
        ),
        .target(
            name: "BallSortUI",
            dependencies: ["BallSortKit"],
            path: "Sources/BallSortUI",
            // The build-tool plugin compiles Sources/BallSortUI/Shaders/*.metal
            // into a default.metallib that ends up in this target's resource
            // bundle. Excluding the raw .metal files keeps SPM from also
            // treating them as un-handled resources.
            exclude: ["Shaders"],
            plugins: [
                .plugin(name: "MetalShadersPlugin", package: "scalecode-metal-plugin"),
            ]
        ),
        .testTarget(
            name: "BallSortKitTests",
            dependencies: ["BallSortKit"],
            path: "Tests/BallSortKitTests"
        ),
    ]
)
