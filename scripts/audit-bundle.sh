#!/usr/bin/env bash
# Checks every static library under build/<target>/<triple>/ before it is bundled:
# - Apple: no object needs a newer OS than the engine's platform floors (minos from LC_BUILD_VERSION).
# - Windows: linked against the DLL C runtime Swift uses (/MD: MSVCRT), never the static one (LIBCMT).
# - C++: libc++ symbols (std::__1) only on Apple, never on Linux or Windows, whose Swift uses
#   libstdc++ and the MSVC STL. Pure C libraries pass trivially.
# Runs from the dependency repo root in bash on any runner; the Apple check runs where otool exists.
set -euo pipefail

# The engine's platform floors per Apple OS (older of the engine's declared minimum and the agreed floor).
floor_for() {
  case "$1" in
    *-apple-macosx*) echo 15.0 ;;
    *-apple-ios*) echo 18.0 ;;
    *-apple-tvos*) echo 26.0 ;;
    *-apple-xros*) echo 26.0 ;;
    *) echo "" ;;
  esac
}
version_gt() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" = "$1" ] && [ "$1" != "$2" ]; }

failures=0
fail() { echo "error: $*" >&2; failures=$((failures + 1)); }

for lib in build/*/*/*.a build/*/*/*.lib; do
  [ -f "$lib" ] || continue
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
      LC_ALL=C grep -aqi 'defaultlib:"\{0,1\}libcmt' "$lib" && fail "$lib uses the static C runtime (LIBCMT); build with /MD"
      LC_ALL=C grep -aqE 'NSt3__1|__1@std@@' "$lib" && fail "$lib uses libc++; Swift on Windows uses the MSVC STL"
      ;;
    *-linux-*)
      LC_ALL=C grep -aq 'NSt3__1' "$lib" && fail "$lib uses libc++; Swift on Linux uses libstdc++"
      ;;
  esac
  true
done

[ "$failures" -eq 0 ] || { echo "audit failed: $failures problem(s)" >&2; exit 1; }
echo "audit passed"
