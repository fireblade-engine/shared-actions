#!/usr/bin/env bash
# Self-test for scripts/next-version.sh: version = upstream MAJOR.MINOR, PATCH = upstream patch x 100 + revision.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
expect() { got="$(printf '%s' "$3" | "$root/scripts/next-version.sh" "$2")"; [ "$got" = "$4" ] || { echo "FAIL: $1: got '$got', want '$4'"; exit 1; }; }
expect "first release of 2.30"          2.30   ""                          2.30.0
expect "second release of 2.30"         2.30   "2.30.0"                    2.30.1
expect "unordered tags"                 2.30   $'2.30.1\n2.30.0\n2.29.4'   2.30.2
expect "new upstream version restarts"  2.34   $'2.30.0\n2.30.1'           2.34.0
expect "upstream patch"                 6.0.2  ""                          6.0.200
expect "upstream patch, next revision"  6.0.2  $'6.0.200\n6.0.105'         6.0.201
expect "other tags ignored"             2.30   $'v2.30.5\n2.30.0-beta\nlatest' 2.30.0
tags="$(for r in $(seq 0 99); do echo "2.30.$r"; done)"
if printf '%s' "$tags" | "$root/scripts/next-version.sh" 2.30 >/dev/null 2>&1; then echo "FAIL: no error at 100 releases"; exit 1; fi
message="$("$root/scripts/next-version.sh" 2.30 2>&1 <<<"$tags" || true)"
grep -q '100 releases' <<<"$message" || { echo "FAIL: cap message"; exit 1; }
echo "PASS next-version"
