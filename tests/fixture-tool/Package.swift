// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
let binaries: [Target] = []
// END BINARIES

// A tool repo has no products or targets of its own; the release only needs the binaries block.
let package = Package(name: "fixture-tool", targets: binaries)
