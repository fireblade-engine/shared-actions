#!/usr/bin/env bash
# Self-test for scripts/audit-bundle.sh: it accepts compliant build/ output and rejects static libraries
# above the Apple floors, built against the static Windows C runtime, or with the wrong C++ standard library.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cd "$work"
expect_fail() { if "$root/scripts/audit-bundle.sh" >/dev/null 2>&1; then echo "FAIL: accepted $1"; exit 1; fi; }
expect_pass() { "$root/scripts/audit-bundle.sh" >/dev/null || { echo "FAIL: rejected $1"; exit 1; }; }
reset() { rm -rf build; mkdir -p "build/CFixture_$1/include" "build/CFixture_$1/$2"; }

# Windows: the static library's linker directives name the C runtime.
reset Windows x86_64-unknown-windows-msvc
printf 'junk -defaultlib:MSVCRT junk' > build/CFixture_Windows/x86_64-unknown-windows-msvc/CFixture.lib
expect_pass "a /MD Windows library"
printf 'junk -defaultlib:LIBCMT junk' > build/CFixture_Windows/x86_64-unknown-windows-msvc/CFixture.lib
expect_fail "a /MT Windows library"
# shellcheck disable=SC2016 # literal MSVC-mangled name
printf 'junk -defaultlib:MSVCRT ?size@?$basic_string@DU?$char_traits@D@__1@std@@ junk' > build/CFixture_Windows/x86_64-unknown-windows-msvc/CFixture.lib
expect_fail "a libc++ Windows library"

# Linux: libc++ symbols (std::__1) instead of libstdc++.
reset Linux x86_64-unknown-linux-gnu
printf 'junk _ZNSt7__cxx1112basic_stringIcEE junk' > build/CFixture_Linux/x86_64-unknown-linux-gnu/libCFixture.a
expect_pass "a libstdc++ Linux library"
printf 'junk _ZNSt3__112basic_stringIcEE junk' > build/CFixture_Linux/x86_64-unknown-linux-gnu/libCFixture.a
expect_fail "a libc++ Linux library"

# Apple: the minimum OS of each object must not exceed the floor (needs Xcode; macOS only).
if [ "$(uname -s)" = Darwin ]; then
  reset Apple arm64-apple-macosx
  echo 'int fixture(void) { return 1; }' > f.c
  xcrun clang -c f.c -o f.o -target arm64-apple-macosx15.0 && ar rcs build/CFixture_Apple/arm64-apple-macosx/libCFixture.a f.o
  expect_pass "a macOS 15 library"
  xcrun clang -c f.c -o f.o -target arm64-apple-macosx26.0 && rm -f build/CFixture_Apple/arm64-apple-macosx/libCFixture.a && ar rcs build/CFixture_Apple/arm64-apple-macosx/libCFixture.a f.o
  expect_fail "a macOS 26 library"
fi
echo "PASS audit-bundle"
