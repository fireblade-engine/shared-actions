#!/usr/bin/env bash
# Compiles the fixture for every Apple triple the blueprint covers, at the platform floors.
set -euo pipefail
out=build/CFixture_Apple
mkdir -p "$out/include"; cp csrc/include/* "$out/include/"
while read -r triple target sdk; do
  mkdir -p "$out/$triple"
  xcrun --sdk "$sdk" clang -O2 -target "$target" -Icsrc/include -c csrc/fixture.c -o "$out/$triple/fixture.o"
  ar rcs "$out/$triple/libCFixture.a" "$out/$triple/fixture.o"; rm "$out/$triple/fixture.o"
done <<'TRIPLES'
arm64-apple-macosx arm64-apple-macosx15.0 macosx
arm64-apple-ios arm64-apple-ios18.0 iphoneos
arm64-apple-ios-simulator arm64-apple-ios18.0-simulator iphonesimulator
arm64-apple-tvos arm64-apple-tvos26.0 appletvos
arm64-apple-tvos-simulator arm64-apple-tvos26.0-simulator appletvsimulator
arm64-apple-xros arm64-apple-xros26.0 xros
arm64-apple-xros-simulator arm64-apple-xros26.0-simulator xrsimulator
TRIPLES
