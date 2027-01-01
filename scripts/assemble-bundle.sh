#!/usr/bin/env bash
# Turns each build/<target>/ written by a repo's compile script into dist/<target>.artifactbundle.zip, an SE-0482
# static-library artifact bundle. Layout read: build/<target>/include/ (headers + module.modulemap)
# and build/<target>/<triple>/<one static library>, plus an optional build/<target>/runtime/ of files the wrapper
# loads at run time (copied as is, see docs/dependency-repos.md). The repo's LICENSES/ and, if present, its own LICENSE are copied into every bundle.
# A target folder without include/ is an executable artifact: build/<Name>_<Family>/<triple>/<Name>[.exe] becomes the
# variant bin/<triple>/<Name>[.exe] under the key <Name> ("type": "executable"); the zip keeps the folder name.
# Its optional runtime/ holds files that belong to the program.
# Runs from the dependency repo root, in bash on macOS, Linux and Windows (Git Bash); zips with cmake.
set -euo pipefail

if [ ! -d LICENSES ] || [ -z "$(ls -A LICENSES)" ]; then echo "error: LICENSES/ is missing or empty" >&2; exit 1; fi
[ -d build ] || { echo "error: build/ is missing; run the compile script first" >&2; exit 1; }
mkdir -p dist

for target_dir in build/*/; do
  target="$(basename "$target_dir")"
  if [ ! -d "$target_dir/include" ]; then
    name="${target%_*}"
    staging="$(mktemp -d)"
    bundle="$staging/$name.artifactbundle"  # bare name: consumers look up <name>.artifactbundle/bin/<triple>/
    mkdir -p "$bundle/bin"
    cp -R LICENSES "$bundle/LICENSES"
    [ ! -f LICENSE ] || cp LICENSE "$bundle/LICENSE"
    [ ! -d "$target_dir/runtime" ] || cp -R "$target_dir/runtime" "$bundle/runtime"
    variants=()
    for triple_dir in "$target_dir"*/; do
      triple="$(basename "$triple_dir")"
      [ "$triple" != runtime ] || continue
      exe=""
      for candidate in "$triple_dir$name" "$triple_dir$name.exe"; do [ -f "$candidate" ] && exe="$candidate"; done
      [ -n "$exe" ] || { echo "error: $target/$triple has no executable $name" >&2; exit 1; }
      mkdir -p "$bundle/bin/$triple"
      cp "$exe" "$bundle/bin/$triple/"
      variants+=("{\"path\":\"bin/$triple/$(basename "$exe")\",\"supportedTriples\":[\"$triple\"]}")
    done
    [ ${#variants[@]} -gt 0 ] || { echo "error: $target has no triple folders" >&2; exit 1; }
    joined="$(IFS=,; echo "${variants[*]}")"
    printf '{"schemaVersion":"1.0","artifacts":{"%s":{"version":"1.0.0","type":"executable","variants":[%s]}}}\n' "$name" "$joined" > "$bundle/info.json"
    rm -f "dist/$target.artifactbundle.zip"
    (cd "$staging" && cmake -E tar cf "$OLDPWD/dist/$target.artifactbundle.zip" --format=zip "$name.artifactbundle")
    rm -rf "$staging"
    echo "assembled dist/$target.artifactbundle.zip (executable $name, ${#variants[@]} variants)"
    continue
  fi
  [ -f "$target_dir/include/module.modulemap" ] || { echo "error: $target has no include/module.modulemap" >&2; exit 1; }
  staging="$(mktemp -d)"
  bundle="$staging/$target.artifactbundle"
  mkdir -p "$bundle/lib"
  cp -R "$target_dir/include" "$bundle/include"
  cp -R LICENSES "$bundle/LICENSES"
  [ ! -f LICENSE ] || cp LICENSE "$bundle/LICENSE"
  [ -d "$target_dir/runtime" ] && cp -R "$target_dir/runtime" "$bundle/runtime"
  variants=()
  for triple_dir in "$target_dir"*/; do
    triple="$(basename "$triple_dir")"
    case "$triple" in include|runtime) continue ;; esac
    lib=""
    for candidate in "$triple_dir"*.a "$triple_dir"*.lib; do [ -f "$candidate" ] && lib="$candidate"; done
    [ -n "$lib" ] || { echo "error: $target/$triple has no static library" >&2; exit 1; }
    mkdir -p "$bundle/lib/$triple"
    cp "$lib" "$bundle/lib/$triple/"
    variants+=("{\"path\":\"lib/$triple/$(basename "$lib")\",\"supportedTriples\":[\"$triple\"],\"staticLibraryMetadata\":{\"headerPaths\":[\"include\"],\"moduleMapPath\":\"include/module.modulemap\"}}")
  done
  [ ${#variants[@]} -gt 0 ] || { echo "error: $target has no triple folders" >&2; exit 1; }
  joined="$(IFS=,; echo "${variants[*]}")"
  printf '{"schemaVersion":"1.0","artifacts":{"%s":{"version":"1.0.0","type":"staticLibrary","variants":[%s]}}}\n' "$target" "$joined" > "$bundle/info.json"
  rm -f "dist/$target.artifactbundle.zip"
  (cd "$staging" && cmake -E tar cf "$OLDPWD/dist/$target.artifactbundle.zip" --format=zip "$target.artifactbundle")
  rm -rf "$staging"
  echo "assembled dist/$target.artifactbundle.zip (${#variants[@]} variants)"
done
