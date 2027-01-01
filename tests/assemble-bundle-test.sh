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
echo 'own' > LICENSE
mkdir -p build/CFixture_Apple/runtime && echo '{}' > build/CFixture_Apple/runtime/manifest.json

"$root/scripts/assemble-bundle.sh"

test -f dist/CFixture_Apple.artifactbundle.zip || { echo "FAIL: no dist/CFixture_Apple.artifactbundle.zip"; exit 1; }
mkdir unpacked && (cd unpacked && cmake -E tar xf ../dist/CFixture_Apple.artifactbundle.zip)
b=unpacked/CFixture_Apple.artifactbundle
for f in info.json LICENSE include/module.modulemap include/fixture.h LICENSES/fixture.txt \
         lib/arm64-apple-macosx/libCFixture.a lib/arm64-apple-ios/libCFixture.a runtime/manifest.json; do
  test -f "$b/$f" || { echo "FAIL: missing $f"; exit 1; }
done
test "$(jq -r '.artifacts.CFixture_Apple.type' "$b/info.json")" = staticLibrary
test "$(jq -r '[.artifacts.CFixture_Apple.variants[].supportedTriples[0]] | sort | join(",")' "$b/info.json")" = "arm64-apple-ios,arm64-apple-macosx"

# An executable family (no include/) becomes an executable artifact keyed by the bare name.
rm -rf build dist unpacked
mkdir -p build/ftool_Apple/arm64-apple-macosx build/ftool_Apple/runtime build/ftool_Windows/x86_64-unknown-windows-msvc
: > build/ftool_Apple/arm64-apple-macosx/ftool
: > build/ftool_Windows/x86_64-unknown-windows-msvc/ftool.exe
echo page > build/ftool_Apple/runtime/page.html
"$root/scripts/assemble-bundle.sh"
# The inner folder carries the bare name, with no family suffix: consumers look up <name>.artifactbundle/bin/<triple>/.
for fam in Apple Windows; do mkdir -p "unpacked/$fam" && (cd "unpacked/$fam" && cmake -E tar xf "../../dist/ftool_$fam.artifactbundle.zip"); done
test "$(ls unpacked/Apple)" = ftool.artifactbundle
test "$(ls unpacked/Windows)" = ftool.artifactbundle
test "$(jq -r '.artifacts.ftool | [.type, .variants[0].path, .variants[0].supportedTriples[0]] | join(" ")' unpacked/Apple/ftool.artifactbundle/info.json)" = "executable bin/arm64-apple-macosx/ftool arm64-apple-macosx"
test -f unpacked/Apple/ftool.artifactbundle/bin/arm64-apple-macosx/ftool
test "$(jq -r '.artifacts.ftool.variants[0].path' unpacked/Windows/ftool.artifactbundle/info.json)" = bin/x86_64-unknown-windows-msvc/ftool.exe
test -f unpacked/Windows/ftool.artifactbundle/bin/x86_64-unknown-windows-msvc/ftool.exe
# Files that belong to the program travel in runtime/, which is no platform of its own.
test -f unpacked/Apple/ftool.artifactbundle/runtime/page.html
test "$(jq '.artifacts.ftool.variants | length' unpacked/Apple/ftool.artifactbundle/info.json)" = 1
test ! -e unpacked/Windows/ftool.artifactbundle/runtime
test -f unpacked/Apple/ftool.artifactbundle/LICENSES/fixture.txt
test -f unpacked/Apple/ftool.artifactbundle/LICENSE

# The repo's own LICENSE is optional.
rm -rf dist LICENSE
"$root/scripts/assemble-bundle.sh" >/dev/null

# Without LICENSES/ the helper must refuse.
rm -rf LICENSES dist
if "$root/scripts/assemble-bundle.sh" 2>/dev/null; then echo "FAIL: assembled without LICENSES/"; exit 1; fi
echo "PASS assemble-bundle"
