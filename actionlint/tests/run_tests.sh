#!/usr/bin/env bash
# Offline tests for actionlint/scripts/run_actionlint.sh: fake uname, curl and actionlint, no network.
# The script runs with the same bash as this file, so `/bin/bash <this file>` checks bash 3.2 on macOS.
# Usage: actionlint/tests/run_tests.sh   (needs bash, tar, gzip, sha256sum or shasum)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../scripts/run_actionlint.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
pass=0
fail() { echo "FAIL: $*"; cat "$tmp/log" 2> /dev/null || true; exit 1; }
ok() { pass=$((pass + 1)); echo "ok - $*"; }

# Release tarball with a fake actionlint that records its arguments (the first two are -format).
mkdir "$tmp/release" "$tmp/bin" "$tmp/shasum-only"
cat > "$tmp/release/actionlint" <<'FAKE'
#!/bin/sh
shift 2
: > "$FAKE_ARGS"
for a in "$@"; do echo "$a" >> "$FAKE_ARGS"; done
exit "${FAKE_STATUS:-0}"
FAKE
chmod +x "$tmp/release/actionlint"
tar -czf "$tmp/release.tar.gz" -C "$tmp/release" actionlint

if command -v sha256sum > /dev/null 2>&1; then
  sha="$(sha256sum "$tmp/release.tar.gz" | cut -d' ' -f1)"
  real_sum="$(command -v sha256sum)"
  real_args=""
else
  sha="$(shasum -a 256 "$tmp/release.tar.gz" | cut -d' ' -f1)"
  real_sum="$(command -v shasum)"
  real_args="-a 256"
fi

cat > "$tmp/bin/uname" <<'FAKE'
#!/bin/sh
case "$1" in
  -s) echo "$FAKE_OS" ;;
  -m) echo "$FAKE_ARCH" ;;
esac
FAKE
cat > "$tmp/bin/curl" <<'FAKE'
#!/bin/sh
out=""
while [ "$#" -gt 1 ]; do
  [ "$1" = "-o" ] && out="$2"
  shift
done
echo "$1" > "$FAKE_URL"
cp "$FAKE_TARBALL" "$out"
FAKE
chmod +x "$tmp/bin/uname" "$tmp/bin/curl"

# A PATH with shasum and no sha256sum, as on macOS 14.
for tool in mktemp cut tar gzip cp chmod; do
  ln -s "$(command -v "$tool")" "$tmp/shasum-only/$tool"
done
cat > "$tmp/shasum-only/shasum" <<FAKE
#!/bin/sh
[ "\$1 \$2" = "-a 256" ] || exit 2
shift 2
exec "$real_sum" $real_args "\$@"
FAKE
chmod +x "$tmp/shasum-only/shasum"

run() { # <os> <arch> <linux sha> <darwin sha> <files> <args> [PATH after the fakes]
  rm -f "$tmp/args" "$tmp/url" "$tmp/summary"
  status=0
  PATH="$tmp/bin:${7:-$PATH}" FAKE_OS="$1" FAKE_ARCH="$2" FAKE_TARBALL="$tmp/release.tar.gz" \
    FAKE_URL="$tmp/url" FAKE_ARGS="$tmp/args" RUNNER_TEMP="$tmp" GITHUB_STEP_SUMMARY="$tmp/summary" \
    ACTIONLINT_VERSION=9.9.9 ACTIONLINT_SHA256_LINUX_AMD64="$3" ACTIONLINT_SHA256_DARWIN_ARM64="$4" \
    INPUT_FILES="$5" INPUT_ARGS="$6" \
    "$BASH" "$script" > "$tmp/log" 2>&1 || status=$?
}

run Linux x86_64 "$sha" bad "" ""
[[ "$status" -eq 0 ]] || fail "linux x86_64 exit $status"
[[ "$(cat "$tmp/url")" == */v9.9.9/actionlint_9.9.9_linux_amd64.tar.gz ]] || fail "linux url"
[[ -f "$tmp/args" && ! -s "$tmp/args" ]] || fail "empty inputs must pass no arguments"
grep -q 'actionlint v9.9.9: passed' "$tmp/summary" || fail "summary"
ok "linux x86_64 downloads linux_amd64, empty inputs"

run Darwin arm64 bad "$sha" "a.yml b.yml" "-color -verbose"
[[ "$status" -eq 0 ]] || fail "darwin arm64 exit $status"
[[ "$(cat "$tmp/url")" == */v9.9.9/actionlint_9.9.9_darwin_arm64.tar.gz ]] || fail "darwin url"
[[ "$(tr '\n' ' ' < "$tmp/args")" == "-color -verbose a.yml b.yml " ]] || fail "arguments"
ok "macOS arm64 downloads darwin_arm64, files and args"

for platform in "Linux aarch64" "Darwin x86_64"; do
  run "${platform% *}" "${platform#* }" "$sha" "$sha" "" ""
  [[ "$status" -eq 1 ]] || fail "$platform exit $status"
  grep -q "::error::actionlint: unsupported platform '$platform'" "$tmp/log" || fail "$platform message"
  [[ ! -e "$tmp/url" ]] || fail "$platform must not download"
  ok "unsupported platform: $platform"
done

run Linux x86_64 bad "$sha" "" ""
[[ "$status" -eq 1 ]] || fail "mismatch exit $status"
grep -q '::error::actionlint checksum mismatch' "$tmp/log" || fail "mismatch message"
[[ ! -e "$tmp/args" ]] || fail "actionlint ran after a checksum mismatch"
ok "checksum mismatch stops before actionlint runs"

run Darwin arm64 bad "$sha" "" "" "$tmp/shasum-only"
[[ "$status" -eq 0 ]] || fail "shasum fallback exit $status"
ok "uses shasum when sha256sum is missing"

FAKE_STATUS=3 run Linux x86_64 "$sha" bad "" ""
[[ "$status" -eq 3 ]] || fail "exit code $status, expected 3"
grep -q 'actionlint v9.9.9: failed (exit 3)' "$tmp/summary" || fail "failed summary"
ok "keeps the actionlint exit code"

echo "$pass tests passed"
