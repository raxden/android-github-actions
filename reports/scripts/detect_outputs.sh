#!/usr/bin/env bash
# Tells whether unit test outputs exist (downloaded artifact or files in the workspace).
#
# Env:
#   DOWNLOAD
#   DOWNLOAD_OUTCOME
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${DOWNLOAD?DOWNLOAD is required}"
: "${DOWNLOAD_OUTCOME?DOWNLOAD_OUTCOME is required}"

found=false
if [[ "$DOWNLOAD" != "false" ]]; then
  if [[ "$DOWNLOAD_OUTCOME" == "success" ]]; then found=true; fi
elif [[ -n "$(find . \( -path '*/build/test-results/*' -name 'TEST-*.xml' -o -path '*/build/outputs/unit_test_code_coverage/*' -name '*.exec' \) -type f -print -quit)" ]]; then
  found=true
fi
echo "found=${found}" >> "$GITHUB_OUTPUT"
