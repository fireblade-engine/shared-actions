#!/usr/bin/env bash
# Prints the next release version for an upstream version, given the repo's existing tags on stdin
# (one per line). MAJOR.MINOR come from upstream; PATCH = upstream patch x 100 + revision, where the
# revision (0-99) is one more than the highest existing release of the same upstream version.
# Example: upstream 2.30 -> 2.30.0, 2.30.1, ...; upstream 6.0.2 -> 6.0.200, 6.0.201, ...
set -euo pipefail
upstream="${1:?usage: next-version.sh <upstream MAJOR.MINOR[.PATCH]> < tags}"
[[ "$upstream" =~ ^([0-9]+)\.([0-9]+)(\.([0-9]+))?$ ]] || { echo "error: upstream version '$upstream' is not MAJOR.MINOR[.PATCH]" >&2; exit 1; }
major="${BASH_REMATCH[1]}"; minor="${BASH_REMATCH[2]}"; upatch="${BASH_REMATCH[4]:-0}"

highest=-1
while IFS= read -r tag || [ -n "$tag" ]; do
  [[ "$tag" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]] || continue
  if [ "${BASH_REMATCH[1]}" != "$major" ] || [ "${BASH_REMATCH[2]}" != "$minor" ]; then continue; fi
  patch="${BASH_REMATCH[3]}"
  [ $((patch / 100)) -eq "$upatch" ] || continue
  revision=$((patch % 100))
  [ "$revision" -gt "$highest" ] && highest="$revision"
done
next=$((highest + 1))
[ "$next" -le 99 ] || { echo "error: upstream $upstream already has 100 releases; a person decides how to continue" >&2; exit 1; }
echo "$major.$minor.$((upatch * 100 + next))"
