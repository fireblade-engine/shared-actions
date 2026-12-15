#!/usr/bin/env bash
# Compiles the fixture tool for Linux x86_64 with swiftc and the static Swift stdlib.
set -euo pipefail
out=build/ftool_Linux; triple=x86_64-unknown-linux-gnu
mkdir -p "$out/$triple"
swiftc -O -static-stdlib Sources/main.swift -o "$out/$triple/ftool"
