// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
let binaries: [Target] = []
// END BINARIES

let package = Package(
    name: "swift-fixture",
    platforms: [.macOS(.v15), .iOS(.v18), .tvOS(.v26), .visionOS(.v26)],
    products: [.library(name: "Fixture", targets: ["Fixture"])],
    targets: binaries + [
        .target(name: "Fixture", dependencies: binaries.map { .target(name: $0.name) }),
        .testTarget(name: "FixtureTests", dependencies: ["Fixture"])
    ]
)
