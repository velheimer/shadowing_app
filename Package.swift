// swift-tools-version: 5.9
import PackageDescription

// The platform-independent storage and timing code can be tested without an iOS simulator.
let package = Package(
    name: "ShadowingCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "ShadowingCore", targets: ["ShadowingCore"])],
    targets: [
        .target(name: "ShadowingCore", path: "Shadowing/Core"),
        .testTarget(name: "ShadowingCoreTests", dependencies: ["ShadowingCore"], path: "Tests/ShadowingCoreTests")
    ]
)

