#!/usr/bin/env bash
# Self-test for scripts/platforms.sh: every question has an answer from platforms.json, unknown ones fail.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
p() { bash "$root/scripts/platforms.sh" "$@"; }
[[ "$(p swift)" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || { echo "FAIL: swift"; exit 1; }
for family in apple linux windows; do [ -n "$(p runner "$family")" ] || { echo "FAIL: runner $family"; exit 1; }; done
[ "$(p apple-triples | wc -l | tr -d ' ')" = 7 ] || { echo "FAIL: seven Apple triples"; exit 1; }
while read -r folder target sdk floor; do
  [ "$(p floor "$folder")" = "$floor" ] || { echo "FAIL: floor of $folder"; exit 1; }
  [[ "$target" == *"$floor"* && -n "$sdk" ]] || { echo "FAIL: line for $folder"; exit 1; }
done < <(p apple-triples)
[ -z "$(p floor x86_64-unknown-linux-gnu)" ] || { echo "FAIL: Linux has no Apple floor"; exit 1; }
if p runner plan9 2>/dev/null; then echo "FAIL: unknown family accepted"; exit 1; fi
echo "PASS platforms"
