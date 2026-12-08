#!/usr/bin/env bash
# Downloads actionlint, checks its checksum and lints the given files.
#
# Env:
#   ACTIONLINT_VERSION
#   ACTIONLINT_SHA256
#   INPUT_FILES
#   INPUT_ARGS
#   GITHUB_STEP_SUMMARY (set by the runner)
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${ACTIONLINT_VERSION?ACTIONLINT_VERSION is required}"
: "${ACTIONLINT_SHA256?ACTIONLINT_SHA256 is required}"
: "${INPUT_FILES?INPUT_FILES is required}"
: "${INPUT_ARGS?INPUT_ARGS is required}"

archive="actionlint_${ACTIONLINT_VERSION}_linux_amd64.tar.gz"
url="https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/${archive}"
dir="$(mktemp -d "${RUNNER_TEMP}/actionlint.XXXXXX")"

curl -fsSL --retry 3 -o "${dir}/${archive}" "$url"
actual="$(sha256sum "${dir}/${archive}" | cut -d' ' -f1)"
if [[ "$actual" != "$ACTIONLINT_SHA256" ]]; then
  echo "::error::actionlint checksum mismatch (expected ${ACTIONLINT_SHA256}, got ${actual})"
  exit 1
fi
tar -xzf "${dir}/${archive}" -C "$dir" actionlint

# Intentional word splitting: inputs are space-separated lists.
read -r -a files <<< "$INPUT_FILES"
read -r -a extra <<< "$INPUT_ARGS"

status=0
# shellcheck disable=SC2016
"${dir}/actionlint" \
  -format '{{range $err := .}}::error file={{$err.Filepath}},line={{$err.Line}},col={{$err.Column}}::{{$err.Message}}\n{{end}}' \
  "${extra[@]}" "${files[@]}" || status=$?

if [[ "$status" -eq 0 ]]; then
  echo "actionlint v${ACTIONLINT_VERSION}: passed" >> "$GITHUB_STEP_SUMMARY"
else
  echo "actionlint v${ACTIONLINT_VERSION}: failed (exit ${status})" >> "$GITHUB_STEP_SUMMARY"
fi
exit "$status"
