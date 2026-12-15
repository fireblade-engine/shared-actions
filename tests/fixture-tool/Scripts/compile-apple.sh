#!/usr/bin/env bash
# Compiles the fixture tool (Swift) for macOS at the platform floor; a tool has no include/, so it assembles as an executable.
set -euo pipefail
out=build/ftool_Apple
# Triples and floors come from shared-actions (platforms.json); the build action sets FRB_SHARED_ACTIONS.
while read -r triple target sdk _floor; do
  [ "$triple" = arm64-apple-macosx ] || continue
  mkdir -p "$out/$triple"
  xcrun --sdk "$sdk" swiftc -O -target "$target" Sources/main.swift -o "$out/$triple/ftool"
done < <(bash "${FRB_SHARED_ACTIONS:?set FRB_SHARED_ACTIONS to a shared-actions checkout}/scripts/platforms.sh" apple-triples)
