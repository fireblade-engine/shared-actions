#!/usr/bin/env bash
# Reads a workflow run's jobs (the JSON of `gh api repos/<repo>/actions/runs/<id>/attempts/<n>/jobs`) on stdin and
# prints the names of jobs GitHub cancelled before they ran a single step: they never got a runner (hosted macOS
# runners were short for weeks in December 2026, actions/runner-images#15291). Such jobs are safe to run again.
set -euo pipefail
jq -r '.jobs[] | select(.conclusion == "cancelled" and ((.steps // []) | length) == 0) | .name'
