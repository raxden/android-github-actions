#!/usr/bin/env bash
# Downloads actionlint, checks its checksum and lints the given files.
# Supports Linux x86_64 and macOS arm64. Must run in bash 3.2 (macOS /bin/bash).
#
# Env:
#   ACTIONLINT_VERSION
#   ACTIONLINT_SHA256_LINUX_AMD64
#   ACTIONLINT_SHA256_DARWIN_ARM64
#   INPUT_FILES
#   INPUT_ARGS
#   GITHUB_STEP_SUMMARY (set by the runner)
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${ACTIONLINT_VERSION?ACTIONLINT_VERSION is required}"
: "${ACTIONLINT_SHA256_LINUX_AMD64?ACTIONLINT_SHA256_LINUX_AMD64 is required}"
: "${ACTIONLINT_SHA256_DARWIN_ARM64?ACTIONLINT_SHA256_DARWIN_ARM64 is required}"
: "${INPUT_FILES?INPUT_FILES is required}"
: "${INPUT_ARGS?INPUT_ARGS is required}"

platform="$(uname -s) $(uname -m)"
case "$platform" in
  "Linux x86_64")
    asset="linux_amd64"
    expected="$ACTIONLINT_SHA256_LINUX_AMD64"
    ;;
  "Darwin arm64")
    asset="darwin_arm64"
    expected="$ACTIONLINT_SHA256_DARWIN_ARM64"
    ;;
  *)
    echo "::error::actionlint: unsupported platform '${platform}' (supported: Linux x86_64, Darwin arm64)"
    exit 1
    ;;
esac

archive="actionlint_${ACTIONLINT_VERSION}_${asset}.tar.gz"
url="https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/${archive}"
dir="$(mktemp -d "${RUNNER_TEMP}/actionlint.XXXXXX")"

curl -fsSL --retry 3 -o "${dir}/${archive}" "$url"
# macOS 14 has shasum but no sha256sum.
if command -v sha256sum > /dev/null 2>&1; then
  actual="$(sha256sum "${dir}/${archive}" | cut -d' ' -f1)"
else
  actual="$(shasum -a 256 "${dir}/${archive}" | cut -d' ' -f1)"
fi
if [[ "$actual" != "$expected" ]]; then
  echo "::error::actionlint checksum mismatch (expected ${expected}, got ${actual})"
  exit 1
fi
tar -xzf "${dir}/${archive}" -C "$dir" actionlint

# Intentional word splitting: inputs are space-separated lists.
# ${a[@]+...} below: bash 3.2 treats an empty array as unbound under `set -u`.
read -r -a files <<< "$INPUT_FILES"
read -r -a extra <<< "$INPUT_ARGS"

status=0
# shellcheck disable=SC2016
"${dir}/actionlint" \
  -format '{{range $err := .}}::error file={{$err.Filepath}},line={{$err.Line}},col={{$err.Column}}::{{$err.Message}}\n{{end}}' \
  ${extra[@]+"${extra[@]}"} ${files[@]+"${files[@]}"} || status=$?

if [[ "$status" -eq 0 ]]; then
  echo "actionlint v${ACTIONLINT_VERSION}: passed" >> "$GITHUB_STEP_SUMMARY"
else
  echo "actionlint v${ACTIONLINT_VERSION}: failed (exit ${status})" >> "$GITHUB_STEP_SUMMARY"
fi
exit "$status"
