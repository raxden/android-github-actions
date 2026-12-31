#!/usr/bin/env bash
# Offline tests for the konan_cache script: fake version catalogs, no network.
# Usage: konan_cache/tests/run_tests.sh   (needs bash)
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../scripts/read_kotlin_version.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
run() { (cd "$tmp" && GITHUB_OUTPUT="$tmp/output" bash "$script") > "$tmp/out.txt" 2>&1; }

mkdir -p "$tmp/gradle"
printf '[versions]\nkotlinCoroutines = "1.0.0"\nkotlin = "2.3.21" # comment\n' > "$tmp/gradle/libraries.versions.toml"
run || fail "read: $(cat "$tmp/out.txt")"
grep -qx 'version=2.3.21' "$tmp/output" || fail "output: $(cat "$tmp/output")"
echo "ok - reads the kotlin version"

rm "$tmp/output"
printf '[versions]\nagp = "9.0.0"\n' > "$tmp/gradle/libraries.versions.toml"
run && fail "a catalog without kotlin should fail"
grep -q '::error::No kotlin version' "$tmp/out.txt" || fail "message: $(cat "$tmp/out.txt")"
[[ ! -s "$tmp/output" ]] || fail "no output expected"
echo "ok - fails without a kotlin version"
