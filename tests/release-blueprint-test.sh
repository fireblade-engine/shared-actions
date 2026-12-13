#!/usr/bin/env bash
# Self-test for scripts/release-blueprint.sh: the tag carries every shared-actions reference pinned to
# itself, while the branch it was cut from keeps its references unchanged.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cp -R "$root/.github" "$root/actions" "$root/templates" "$root/scripts" "$work/"
cd "$work"
git init -q -b main && git -c user.name=t -c user.email=t@t add -A && git -c user.name=t -c user.email=t@t commit -qm base
bash scripts/release-blueprint.sh 9.8.7 >/dev/null
refs_at() { git grep -h -E 'shared-actions(/[^@ ]*)?@[^ ]+|shared-actions//renovate/dependency-repo\.json#[^"]+|repository: fireblade-engine/shared-actions, ref: [^ ]+' "$1" -- .github actions templates; }
at_tag="$(refs_at 9.8.7)"; at_main="$(refs_at main)"
if grep -vqE '@9\.8\.7|#9\.8\.7|ref: 9\.8\.7' <<<"$at_tag"; then echo "FAIL: unpinned reference at the tag"; echo "$at_tag"; exit 1; fi
[ "$(wc -l <<<"$at_tag")" -ge 6 ] || { echo "FAIL: too few references found at the tag"; exit 1; }
git grep -q "ref: 9.8.7, path: .shared" 9.8.7 -- .github || { echo "FAIL: checkout ref rewrite broke the YAML"; git grep -n "ref: 9.8.7" 9.8.7 -- .github; exit 1; }
grep -q '@main' <<<"$at_main" || { echo "FAIL: main changed"; exit 1; }
[ "$(git rev-parse --abbrev-ref HEAD)" = main ] || { echo "FAIL: not back on main"; exit 1; }
echo "PASS release-blueprint"
