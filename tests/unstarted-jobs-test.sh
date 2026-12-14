#!/usr/bin/env bash
# Self-test for scripts/unstarted-jobs.sh: only cancelled jobs without any step count as never started.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
got="$(bash "$root/scripts/unstarted-jobs.sh" <<'JSON'
{"jobs":[
 {"name":"Build · Apple","conclusion":"cancelled","steps":[]},
 {"name":"Build · Linux","conclusion":"success","steps":[{"name":"x"}]},
 {"name":"Test · Apple","conclusion":"cancelled","steps":[{"name":"Set up job"}]},
 {"name":"Test · Windows","conclusion":"failure","steps":[{"name":"x"}]},
 {"name":"All checks passed","conclusion":"failure","steps":[]}
]}
JSON
)"
[ "$got" = "Build · Apple" ] || { echo "FAIL: unstarted-jobs: got '$got'"; exit 1; }
echo "PASS unstarted-jobs"
