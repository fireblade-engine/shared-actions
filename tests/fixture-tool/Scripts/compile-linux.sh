#!/usr/bin/env bash
# Compiles the fixture tool for Linux x86_64 with the toolchain's clang.
set -euo pipefail
out=build/ftool_Linux; triple=x86_64-unknown-linux-gnu
mkdir -p "$out/$triple"
clang -O2 csrc/ftool.c -o "$out/$triple/ftool"
