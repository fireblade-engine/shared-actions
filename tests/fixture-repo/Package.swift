// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
let binaries: [Target] = []
// END BINARIES

// BEGIN PLATFORMS (written by the shared-actions manifest writer from its platforms.json; empty on main)
let platforms: [SupportedPlatform] = []
// END PLATFORMS

let package = Package(
    name: "swift-fixture",
    platforms: platforms.isEmpty ? nil : platforms, // SwiftPM rejects an empty list
    products: [.library(name: "Fixture", targets: ["Fixture"])],
    targets: binaries + [
        .target(name: "Fixture", dependencies: binaries.map { .target(name: $0.name) }),
        .testTarget(name: "FixtureTests", dependencies: ["Fixture"])
    ]
)
