#!/usr/bin/env bash
# Self-test for scripts/assemble-bundle.sh: a fake compile output becomes a zipped SE-0482 bundle with licenses.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir -p build/CFixture_Apple/include build/CFixture_Apple/arm64-apple-macosx build/CFixture_Apple/arm64-apple-ios LICENSES
printf 'module CFixture {\n  header "fixture.h"\n  export *\n}\n' > build/CFixture_Apple/include/module.modulemap
echo 'int fixture(void);' > build/CFixture_Apple/include/fixture.h
: > build/CFixture_Apple/arm64-apple-macosx/libCFixture.a
: > build/CFixture_Apple/arm64-apple-ios/libCFixture.a
echo 'MIT' > LICENSES/fixture.txt
mkdir -p build/CFixture_Apple/runtime && echo '{}' > build/CFixture_Apple/runtime/manifest.json

"$root/scripts/assemble-bundle.sh"

test -f dist/CFixture_Apple.artifactbundle.zip || { echo "FAIL: no dist/CFixture_Apple.artifactbundle.zip"; exit 1; }
mkdir unpacked && (cd unpacked && cmake -E tar xf ../dist/CFixture_Apple.artifactbundle.zip)
b=unpacked/CFixture_Apple.artifactbundle
for f in info.json include/module.modulemap include/fixture.h LICENSES/fixture.txt \
         lib/arm64-apple-macosx/libCFixture.a lib/arm64-apple-ios/libCFixture.a runtime/manifest.json; do
  test -f "$b/$f" || { echo "FAIL: missing $f"; exit 1; }
done
test "$(jq -r '.artifacts.CFixture_Apple.type' "$b/info.json")" = staticLibrary
test "$(jq -r '[.artifacts.CFixture_Apple.variants[].supportedTriples[0]] | sort | join(",")' "$b/info.json")" = "arm64-apple-ios,arm64-apple-macosx"

# Without LICENSES/ the helper must refuse.
rm -rf LICENSES dist
if "$root/scripts/assemble-bundle.sh" 2>/dev/null; then echo "FAIL: assembled without LICENSES/"; exit 1; fi
echo "PASS assemble-bundle"
