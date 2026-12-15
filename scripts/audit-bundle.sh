#!/usr/bin/env bash
# Checks every static library under build/<target>/<triple>/ before it is bundled:
# - Apple: no object needs a newer OS than the engine's platform floors (minos from LC_BUILD_VERSION).
# - Windows: linked against the DLL C runtime Swift uses (/MD: MSVCRT), never the static one (LIBCMT).
# - C++: libc++ symbols (std::__1) only on Apple, never on Linux or Windows, whose Swift uses
#   libstdc++ and the MSVC STL. Pure C libraries pass trivially.
# - Executables (a target folder without include/): Apple minos as above; Linux no dynamic libswift* in NEEDED
#   (static Swift stdlib); Windows a PE image for x86_64.
# Runs from the dependency repo root in bash on any runner; the Apple check runs where otool exists.
set -euo pipefail

# The Apple platform floors come from platforms.json.
floor_for() { bash "$(dirname "${BASH_SOURCE[0]}")/platforms.sh" floor "$1"; }
version_gt() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" = "$1" ] && [ "$1" != "$2" ]; }

failures=0
fail() { echo "error: $*" >&2; failures=$((failures + 1)); }

# A static library, or the executable of a target folder without include/.
for lib in build/*/*/*; do
  [ -f "$lib" ] || continue
  exe=false
  [ -d "$(dirname "$(dirname "$lib")")/include" ] || exe=true
  case "$lib" in *.a|*.lib) ;; *) $exe || continue ;; esac
  triple="$(basename "$(dirname "$lib")")"
  case "$triple" in
    *-apple-*)
      floor="$(floor_for "$triple")"
      if [ -n "$floor" ] && command -v otool >/dev/null; then
        while read -r minos; do
          version_gt "$minos" "$floor" && fail "$lib needs $triple $minos, above the floor $floor"
        done < <(otool -l "$lib" | awk '$1 == "minos" { print $2 }' | sort -u)
      fi
      ;;
    *-windows-*)
      if $exe; then
        # PE header: "PE\0\0" at the offset stored at 0x3c, then the machine 0x8664 (x86_64) as little-endian bytes.
        pe_off="$(od -An -tu4 -j60 -N4 "$lib" | tr -d ' ')"
        [ "$(od -An -tx1 -j"${pe_off:-0}" -N6 "$lib" | tr -d ' ')" = 504500006486 ] || fail "$lib is not a PE x86_64 image"
        continue
      fi
      LC_ALL=C grep -aqi 'defaultlib:"\{0,1\}libcmt' "$lib" && fail "$lib uses the static C runtime (LIBCMT); build with /MD"
      LC_ALL=C grep -aqE 'NSt3__1|__1@std@@' "$lib" && fail "$lib uses libc++; Swift on Windows uses the MSVC STL"
      ;;
    *-linux-*)
      if $exe && command -v readelf >/dev/null; then
        grep -q 'NEEDED.*\[libswift' <<<"$(readelf -d "$lib")" && fail "$lib needs a dynamic Swift runtime; link with --static-swift-stdlib"
      fi
      LC_ALL=C grep -aq 'NSt3__1' "$lib" && fail "$lib uses libc++; Swift on Linux uses libstdc++"
      ;;
  esac
  true
done

[ "$failures" -eq 0 ] || { echo "audit failed: $failures problem(s)" >&2; exit 1; }
echo "audit passed"
