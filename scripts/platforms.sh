#!/usr/bin/env bash
# Answers questions about platforms.json, the one place that sets the build platforms of every dependency repo:
# the Swift toolchain, the runner image per family and the Apple platform floors. Renovate updates the toolchain
# and the runners; floors change by hand.
#   platforms.sh swift                 Swift version, e.g. 6.4.3
#   platforms.sh runner <family>       runner image of apple|linux|windows, e.g. macos-26
#   platforms.sh floor <triple>        Apple floor of a triple, e.g. 15.0 for arm64-apple-macosx (empty if not Apple)
#   platforms.sh apple-triples         one line per Apple triple: <folder> <clang target> <sdk> <floor>
#   platforms.sh manifest              the Package.swift platforms list, e.g. [.macOS("15.0"), .iOS("18.0"), …]
set -euo pipefail
file="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/platforms.json"
q() { local v; v=$(jq -er "$1" "$file") || { echo "error: $file has no $1" >&2; exit 1; }; echo "$v"; }
case "${1:-}" in
  swift) q .swift ;;
  runner) q ".runners.${2:?usage: platforms.sh runner <family>}" ;;
  floor)
    case "${2:?usage: platforms.sh floor <triple>}" in
      *-apple-macosx*) q .appleFloors.macOS ;;
      *-apple-ios*) q .appleFloors.iOS ;;
      *-apple-tvos*) q .appleFloors.tvOS ;;
      *-apple-xros*) q .appleFloors.visionOS ;;
      *) echo "" ;;
    esac ;;
  apple-triples)
    mac=$(q .appleFloors.macOS); ios=$(q .appleFloors.iOS); tv=$(q .appleFloors.tvOS); xr=$(q .appleFloors.visionOS)
    printf '%s\n' \
      "arm64-apple-macosx arm64-apple-macosx$mac macosx $mac" \
      "arm64-apple-ios arm64-apple-ios$ios iphoneos $ios" \
      "arm64-apple-ios-simulator arm64-apple-ios$ios-simulator iphonesimulator $ios" \
      "arm64-apple-tvos arm64-apple-tvos$tv appletvos $tv" \
      "arm64-apple-tvos-simulator arm64-apple-tvos$tv-simulator appletvsimulator $tv" \
      "arm64-apple-xros arm64-apple-xros$xr xros $xr" \
      "arm64-apple-xros-simulator arm64-apple-xros$xr-simulator xrsimulator $xr" ;;
  manifest)
    printf '[.macOS("%s"), .iOS("%s"), .tvOS("%s"), .visionOS("%s")]\n' \
      "$(q .appleFloors.macOS)" "$(q .appleFloors.iOS)" "$(q .appleFloors.tvOS)" "$(q .appleFloors.visionOS)" ;;
  *) echo "usage: platforms.sh swift | runner <family> | floor <triple> | apple-triples | manifest" >&2; exit 2 ;;
esac
