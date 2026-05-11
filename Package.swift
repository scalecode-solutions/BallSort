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
                .plugin(name: "CompileMetalShaders"),
            ]
        ),
        .plugin(
            name: "CompileMetalShaders",
            capability: .buildTool(),
            path: "Plugins/CompileMetalShaders"
        ),
        .testTarget(
            name: "BallSortKitTests",
            dependencies: ["BallSortKit"],
            path: "Tests/BallSortKitTests"
        ),
    ]
)
