#!/usr/bin/env bash
# Cuts a shared-actions release: a commit on top of the current branch in which every reference to
# shared-actions itself (composite action @ref, checkout ref, skeleton templates) names the new tag,
# tagged and left off the branch. The branch keeps its @main references; dependency repos use tags.
#   release-blueprint.sh <MAJOR.MINOR.PATCH> [--push]
set -euo pipefail
tag="${1:?usage: release-blueprint.sh <MAJOR.MINOR.PATCH> [--push]}"
[[ "$tag" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "error: '$tag' is not MAJOR.MINOR.PATCH" >&2; exit 1; }
if [ -n "$(git status --porcelain --untracked-files=no)" ]; then echo "error: working tree has uncommitted changes" >&2; exit 1; fi
branch="$(git rev-parse --abbrev-ref HEAD)"

git checkout -q --detach
files=$(git ls-files .github actions templates | grep -E '\.(yml|json)$')
for file in $files; do
  sed -E -i.bak \
    -e "s#(fireblade-engine/shared-actions(/[^@ ]*)?)@[^ \"]+#\1@${tag}#g" \
    -e "s#(fireblade-engine/shared-actions//renovate/dependency-repo\.json)\#[^\"]+#\1\#${tag}#g" \
    -e "s#(repository: fireblade-engine/shared-actions, ref: )[^ },]+#\1${tag}#g" \
    "$file"
  rm -f "$file.bak"
done
git -c user.name="${GIT_AUTHOR_NAME:-github-actions[bot]}" -c user.email="${GIT_AUTHOR_EMAIL:-41898282+github-actions[bot]@users.noreply.github.com}" \
  commit -qam "Release shared-actions $tag"
git tag "$tag"
git checkout -q "$branch"
echo "tagged $tag at $(git rev-parse "$tag")"
if [ "${2:-}" = --push ]; then git push -q origin "refs/tags/$tag"; echo "pushed $tag"; fi
