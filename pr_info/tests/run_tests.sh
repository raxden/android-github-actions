#!/usr/bin/env bash
# Offline tests for the bump rule of pr_info/scripts/resolve.sh: simulates a pull_request event, no network.
# Usage: pr_info/tests/run_tests.sh   (needs bash, grep, sed)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../scripts/resolve.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
pass=0
fail() { echo "FAIL: $*"; exit 1; }

check() { # <expected bump> <title>
  local expected="$1" title="$2" out="$tmp/out" got
  : > "$out"
  rm -f "$tmp/PWNED"
  (
    cd "$tmp"
    GH_TOKEN=x PR_EVENT_TITLE="$title" PR_EVENT_NUMBER=7 COMMIT_MESSAGE="" \
      GITHUB_EVENT_NAME=pull_request GITHUB_OUTPUT="$out" GITHUB_REPOSITORY=o/r GITHUB_SHA=abc \
      bash "$script" > /dev/null 2>&1
  ) || fail "resolve.sh failed for: $title"
  got="$(awk '/^bump<</ { getline; print; exit }' "$out")"
  [[ "$got" == "$expected" ]] || fail "'$title' gave '$got', expected '$expected'"
  [[ ! -e "$tmp/PWNED" ]] || fail "'$title' executed part of the title"
  pass=$((pass + 1))
  echo "ok - $expected: $title"
}

check minor '[Feature] Add x'
check minor '[feature] Add x'
check minor '[FEATURE] Add x'
check minor '[Feature] Minor: x'
check major '[Feature] Major: x'
check major '[Major] x'
check major '[major] x'
check major '[Chore] Major: x'
check major 'major: x'
check minor 'Drop x (minor)'
check patch '[Fix] x'
check patch '[Fix] Restore [Feature] x'
check patch '[CI] Read version bump'
# shellcheck disable=SC2016  # the title is meant to stay literal
check patch '[Fix] "q" `touch PWNED` $(touch PWNED) '"'a'"' ${HOME}'

echo "$pass tests passed"
