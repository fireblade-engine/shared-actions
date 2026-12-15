#!/usr/bin/env bash
# Self-test for scripts/write-binaries.sh: golden outputs for path mode, URL mode, one family and an empty block.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cd "$work"
manifest() {
  cat > Package.swift <<'SWIFT'
// swift-tools-version: 6.2
import PackageDescription

// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
let binaries: [Target] = []
// END BINARIES

let package = Package(name: "swift-fixture", targets: binaries)
SWIFT
}
block() { sed -n '/^\/\/ BEGIN BINARIES/,/^\/\/ END BINARIES/p' Package.swift; }
check() { if [ "$(block)" != "$2" ]; then echo "FAIL: $1"; diff <(block) <(echo "$2"); exit 1; fi; }

mkdir dist
printf a > dist/CFixture_Apple.artifactbundle.zip; printf b > dist/CFixture_Linux.artifactbundle.zip; printf c > dist/CFixture_Windows.artifactbundle.zip
sum() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
sa="$(sum dist/CFixture_Apple.artifactbundle.zip)"; sl="$(sum dist/CFixture_Linux.artifactbundle.zip)"; sw="$(sum dist/CFixture_Windows.artifactbundle.zip)"

manifest; "$root/scripts/write-binaries.sh" path
check "path mode" '// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: "CFixture_Apple", path: "dist/CFixture_Apple.artifactbundle.zip"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CFixture_Linux", path: "dist/CFixture_Linux.artifactbundle.zip"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: "CFixture_Windows", path: "dist/CFixture_Windows.artifactbundle.zip"),
]
#else
let binaries: [Target] = []
#endif
// END BINARIES'

manifest; "$root/scripts/write-binaries.sh" url https://example.com/r/1.0.0
check "url mode" "// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(macOS)
let binaries: [Target] = [
    .binaryTarget(name: \"CFixture_Apple\", url: \"https://example.com/r/1.0.0/CFixture_Apple.artifactbundle.zip\", checksum: \"$sa\"),
]
#elseif os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: \"CFixture_Linux\", url: \"https://example.com/r/1.0.0/CFixture_Linux.artifactbundle.zip\", checksum: \"$sl\"),
]
#elseif os(Windows)
let binaries: [Target] = [
    .binaryTarget(name: \"CFixture_Windows\", url: \"https://example.com/r/1.0.0/CFixture_Windows.artifactbundle.zip\", checksum: \"$sw\"),
]
#else
let binaries: [Target] = []
#endif
// END BINARIES"

rm dist/CFixture_Apple.artifactbundle.zip dist/CFixture_Windows.artifactbundle.zip
manifest; "$root/scripts/write-binaries.sh" path
check "one family" '// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
#if os(Linux)
let binaries: [Target] = [
    .binaryTarget(name: "CFixture_Linux", path: "dist/CFixture_Linux.artifactbundle.zip"),
]
#else
let binaries: [Target] = []
#endif
// END BINARIES'

# The platforms block gets the floors of platforms.json.
cat > Package.swift <<'SWIFT'
// BEGIN BINARIES (written by the shared-actions manifest writer; empty on main, filled at release tags)
let binaries: [Target] = []
// END BINARIES
// BEGIN PLATFORMS (written by the shared-actions manifest writer from its platforms.json; empty on main)
let platforms: [SupportedPlatform] = []
// END PLATFORMS
let package = Package(name: "swift-fixture", platforms: platforms.isEmpty ? nil : platforms, targets: binaries)
SWIFT
"$root/scripts/write-binaries.sh" path
want="let platforms: [SupportedPlatform] = $(bash "$root/scripts/platforms.sh" manifest)"
got="$(sed -n '/^\/\/ BEGIN PLATFORMS/,/^\/\/ END PLATFORMS/p' Package.swift | sed -n 2p)"
[ "$got" = "$want" ] || { echo "FAIL: platforms block"; echo "$got"; exit 1; }
[ "$(grep -c '^let platforms' Package.swift)" = 1 ] || { echo "FAIL: platforms written twice"; exit 1; }
grep -q '^// END PLATFORMS$' Package.swift || { echo "FAIL: END PLATFORMS lost"; exit 1; }

rm dist/*.zip; printf x > dist/CFixture_Plan9.artifactbundle.zip
manifest
if "$root/scripts/write-binaries.sh" path 2>/dev/null; then echo "FAIL: accepted an unknown family"; exit 1; fi
if ! grep -q '^// END BINARIES$' Package.swift || ! grep -q '^let package' Package.swift; then echo "FAIL: manifest damaged"; exit 1; fi
echo "PASS write-binaries"
