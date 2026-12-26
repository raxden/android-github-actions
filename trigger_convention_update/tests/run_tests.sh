#!/usr/bin/env bash
# Offline tests for trigger_convention_update/scripts/dispatch.sh: fake `gh`, no network, no credentials.
# Usage: trigger_convention_update/tests/run_tests.sh   (needs bash)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../scripts/dispatch.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin"
ln -s "$here/fake_gh.sh" "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH"
export FAKE_GH_LOG="$tmp/gh.log"
export GITHUB_STEP_SUMMARY="$tmp/summary.md"
export GH_TOKEN=test-token
export DISPATCH_RETRY_SLEEP_SECONDS=0

pass=0
fail() { echo "FAIL: $*"; [[ ! -f "$tmp/out.txt" ]] || cat "$tmp/out.txt"; exit 1; }
ok() { pass=$((pass + 1)); echo "ok - $*"; }

# run <repo> <event> <version>: sets $rc, output in $tmp/out.txt, calls in $calls
run() {
  : > "$FAKE_GH_LOG"
  : > "$GITHUB_STEP_SUMMARY"
  rc=0
  INPUT_REPOSITORY="$1" INPUT_EVENT_TYPE="$2" INPUT_VERSION="$3" bash "$script" > "$tmp/out.txt" 2>&1 || rc=$?
  calls=$(wc -l < "$FAKE_GH_LOG" | tr -d ' ')
}
good() { run android-convention update-commons-bom 1.2.3; }

# 1. success on the first try
FAKE_GH_FAILS=0 good
[[ $rc -eq 0 && $calls -eq 1 ]] || fail "first try: rc=$rc calls=$calls"
grep -q 'Triggered update-commons-bom on raxden/android-convention with version 1.2.3' "$GITHUB_STEP_SUMMARY" || fail "summary line missing"
ok "success on the first try"

# 2. endpoint and payload
line="$(cat "$FAKE_GH_LOG")"
[[ "$line" == *"--method POST"* ]] || fail "method: $line"
[[ "$line" == *"/repos/raxden/android-convention/dispatches"* ]] || fail "endpoint: $line"
[[ "$line" == *"-f event_type=update-commons-bom"* ]] || fail "event_type: $line"
[[ "$line" == *"-f client_payload[version]=1.2.3"* ]] || fail "version: $line"
ok "endpoint and payload fields"

# 3. 502 twice, then success
FAKE_GH_FAILS=2 FAKE_GH_STATUS=502 FAKE_GH_MESSAGE="Bad Gateway" good
[[ $rc -eq 0 && $calls -eq 3 ]] || fail "502 twice: rc=$rc calls=$calls"
[[ "$(grep -c '::warning::' "$tmp/out.txt")" -eq 2 ]] || fail "expected 2 warnings"
grep -q 'attempt 1/4, HTTP 502' "$tmp/out.txt" || fail "warning text"
ok "502 twice then success (3 calls)"

# 4. network error (no status) is transient
FAKE_GH_FAILS=1 FAKE_GH_STATUS="" good
[[ $rc -eq 0 && $calls -eq 2 ]] || fail "network error: rc=$rc calls=$calls"
ok "network error is retried"

# 5. 429 and 403 rate limit are transient
FAKE_GH_FAILS=1 FAKE_GH_STATUS=429 good
[[ $rc -eq 0 && $calls -eq 2 ]] || fail "429: rc=$rc calls=$calls"
FAKE_GH_FAILS=1 FAKE_GH_STATUS=403 FAKE_GH_MESSAGE="You have exceeded a secondary rate limit" good
[[ $rc -eq 0 && $calls -eq 2 ]] || fail "403 rate limit: rc=$rc calls=$calls"
ok "429 and 403 rate limit are retried"

# 6. permanent errors fail after one call
for status in 401 404 422; do
  FAKE_GH_FAILS=9 FAKE_GH_STATUS=$status good
  [[ $rc -eq 1 && $calls -eq 1 ]] || fail "HTTP $status: rc=$rc calls=$calls"
  grep -q '::error::' "$tmp/out.txt" || fail "HTTP $status: no ::error::"
done
FAKE_GH_FAILS=9 FAKE_GH_STATUS=403 FAKE_GH_MESSAGE="Resource not accessible by personal access token" good
[[ $rc -eq 1 && $calls -eq 1 ]] || fail "plain 403: rc=$rc calls=$calls"
ok "401, 404, 422 and plain 403 fail after 1 call"

# 7. always 503 fails after the max attempts
FAKE_GH_FAILS=99 FAKE_GH_STATUS=503 good
[[ $rc -eq 1 && $calls -eq 4 ]] || fail "always 503: rc=$rc calls=$calls"
grep -q 'failed after 4 attempts' "$tmp/out.txt" || fail "final error text"
[[ ! -s "$GITHUB_STEP_SUMMARY" ]] || fail "summary written on failure"
DISPATCH_MAX_ATTEMPTS=2 FAKE_GH_FAILS=99 FAKE_GH_STATUS=503 good
[[ $rc -eq 1 && $calls -eq 2 ]] || fail "max 2: rc=$rc calls=$calls"
ok "always 503 fails after the max attempts"

# 8. bad inputs are rejected with 0 calls
FAKE_GH_FAILS=0 run android-convention update-commons-bom 1.2
[[ $rc -eq 1 && $calls -eq 0 ]] || fail "bad version 1.2: rc=$rc calls=$calls"
FAKE_GH_FAILS=0 run android-convention update-commons-bom '1.2.3-beta'
[[ $rc -eq 1 && $calls -eq 0 ]] || fail "bad version suffix: rc=$rc calls=$calls"
FAKE_GH_FAILS=0 run android-convention 'Update_Commons' 1.2.3
[[ $rc -eq 1 && $calls -eq 0 ]] || fail "bad event: rc=$rc calls=$calls"
FAKE_GH_FAILS=0 run 'android-convention/x' update-commons-bom 1.2.3
[[ $rc -eq 1 && $calls -eq 0 ]] || fail "bad repo: rc=$rc calls=$calls"
FAKE_GH_FAILS=0 run 'a b' update-commons-bom 1.2.3
[[ $rc -eq 1 && $calls -eq 0 ]] || fail "bad repo space: rc=$rc calls=$calls"
ok "bad version, event and repository rejected with 0 calls"

# 9. bad optional env vars are rejected
for bad in 0 abc -1; do
  DISPATCH_MAX_ATTEMPTS=$bad good
  [[ $rc -eq 1 && $calls -eq 0 ]] || fail "DISPATCH_MAX_ATTEMPTS='$bad': rc=$rc calls=$calls"
done
DISPATCH_RETRY_SLEEP_SECONDS=x good
[[ $rc -eq 1 && $calls -eq 0 ]] || fail "bad sleep: rc=$rc calls=$calls"
ok "invalid DISPATCH_MAX_ATTEMPTS / DISPATCH_RETRY_SLEEP_SECONDS rejected"

echo "All $pass checks passed"
