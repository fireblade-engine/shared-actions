#!/usr/bin/env bash
# Compiles the fixture for every Apple triple the blueprint covers, at the platform floors.
set -euo pipefail
out=build/CFixture_Apple
mkdir -p "$out/include"; cp csrc/include/* "$out/include/"
# Triples and floors come from shared-actions (platforms.json); the build action sets FRB_SHARED_ACTIONS.
while read -r triple target sdk _floor; do
  mkdir -p "$out/$triple"
  xcrun --sdk "$sdk" clang -O2 -target "$target" -Icsrc/include -c csrc/fixture.c -o "$out/$triple/fixture.o"
  ar rcs "$out/$triple/libCFixture.a" "$out/$triple/fixture.o"; rm "$out/$triple/fixture.o"
done < <(bash "${FRB_SHARED_ACTIONS:?set FRB_SHARED_ACTIONS to a shared-actions checkout}/scripts/platforms.sh" apple-triples)
