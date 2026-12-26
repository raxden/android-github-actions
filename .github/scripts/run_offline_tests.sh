#!/usr/bin/env bash
# Runs every offline test script of the repo: <action>/tests/run_tests.sh.
# Needs bash, curl, openssl, python3, jq. No env vars.
# Usage: bash .github/scripts/run_offline_tests.sh
set -euo pipefail

root="$(git rev-parse --show-toplevel)"
cd "$root"

mapfile -t tests < <(git ls-files '*/tests/run_tests.sh')
if [[ ${#tests[@]} -eq 0 ]]; then
  echo "::error::No tests found (expected <action>/tests/run_tests.sh)"
  exit 1
fi

failed=0
for t in "${tests[@]}"; do
  echo "::group::$t"
  if bash "$t"; then
    echo "::endgroup::"
  else
    echo "::endgroup::"
    echo "::error file=$t::Test script failed"
    failed=1
  fi
done
exit "$failed"
