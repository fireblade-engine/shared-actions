#!/usr/bin/env bash
# Rewrites the binaries block of ./Package.swift (between "// BEGIN BINARIES" and "// END BINARIES")
# from the archives in dist/: one binaryTarget per dist/<Target>_<Family>.artifactbundle.zip, grouped into one
# `#if os(...)` branch per family, so a host only declares (and SwiftPM only downloads) its own family.
#   write-binaries.sh path             -> binaryTarget(path: "dist/<file>")   (tests, local builds)
#   write-binaries.sh url <base-url>   -> binaryTarget(url: "<base-url>/<file>", checksum: <sha256>)  (release commits)
# Everything outside the markers is left untouched, except the optional platforms block (see below).
set -euo pipefail
mode="${1:?usage: write-binaries.sh path | url <base-url>}"
base="${2:-}"
[ "$mode" = path ] || { [ "$mode" = url ] && [ -n "$base" ]; } || { echo "usage: write-binaries.sh path | url <base-url>" >&2; exit 2; }
if ! grep -q '^// BEGIN BINARIES' Package.swift || ! grep -q '^// END BINARIES' Package.swift; then
  echo "error: Package.swift has no BEGIN/END BINARIES markers" >&2; exit 1
fi

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }
host_condition() {
  case "$1" in
    Apple) echo 'os(macOS)' ;;
    Linux) echo 'os(Linux)' ;;
    Windows) echo 'os(Windows)' ;;
    *) return 1 ;;
  esac
}

for file in dist/*.zip; do
  [ -f "$file" ] || continue
  family="${file##*_}"; family="${family%.artifactbundle.zip}"
  host_condition "$family" >/dev/null || { echo "error: $file: unknown platform family '$family'" >&2; exit 1; }
done
block="$(mktemp)"; trap 'rm -f "$block"' EXIT
head -n1 < <(grep '^// BEGIN BINARIES' Package.swift) > "$block"
keyword='#if'
for family in Apple Linux Windows; do
  files=(dist/*_"$family".artifactbundle.zip)
  [ -f "${files[0]}" ] || continue
  printf '%s %s\nlet binaries: [Target] = [\n' "$keyword" "$(host_condition "$family")" >> "$block"
  for file in "${files[@]}"; do
    target="$(basename "$file" .artifactbundle.zip)"
    if [ "$mode" = path ]; then
      printf '    .binaryTarget(name: "%s", path: "%s"),\n' "$target" "$file" >> "$block"
    else
      printf '    .binaryTarget(name: "%s", url: "%s/%s.artifactbundle.zip", checksum: "%s"),\n' "$target" "$base" "$target" "$(sha256 "$file")" >> "$block"
    fi
  done
  echo ']' >> "$block"
  keyword='#elseif'
done
if [ "$keyword" = '#if' ]; then
  echo 'let binaries: [Target] = []' >> "$block"
else
  printf '#else\nlet binaries: [Target] = []\n#endif\n' >> "$block"
fi
echo '// END BINARIES' >> "$block"

# The platforms block ("// BEGIN PLATFORMS" … "// END PLATFORMS") gets the floors from platforms.json; a manifest
# without it keeps its own platforms list.
if grep -q '^// BEGIN PLATFORMS' Package.swift && grep -q '^// END PLATFORMS' Package.swift; then
  list="$(bash "$(dirname "${BASH_SOURCE[0]}")/platforms.sh" manifest)"
  awk -v list="$list" '
    /^\/\/ BEGIN PLATFORMS/ { print; print "let platforms: [SupportedPlatform] = " list; skip = 1; next }
    /^\/\/ END PLATFORMS/ { skip = 0 }
    !skip { print }
  ' Package.swift > Package.swift.new && mv Package.swift.new Package.swift
fi

awk -v blockfile="$block" '
  /^\/\/ BEGIN BINARIES/ { while ((getline line < blockfile) > 0) print line; skip = 1; next }
  /^\/\/ END BINARIES/ { skip = 0; next }
  !skip { print }
' Package.swift > Package.swift.new && mv Package.swift.new Package.swift
