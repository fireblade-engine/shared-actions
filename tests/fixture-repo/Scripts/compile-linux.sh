#!/usr/bin/env bash
# Compiles the fixture for Linux x86_64 with the toolchain's clang.
set -euo pipefail
out=build/CFixture_Linux; triple=x86_64-unknown-linux-gnu
mkdir -p "$out/include" "$out/$triple"; cp csrc/include/* "$out/include/"
clang -O2 -fPIC -Icsrc/include -c csrc/fixture.c -o "$out/$triple/fixture.o"
ar rcs "$out/$triple/libCFixture.a" "$out/$triple/fixture.o"; rm "$out/$triple/fixture.o"
