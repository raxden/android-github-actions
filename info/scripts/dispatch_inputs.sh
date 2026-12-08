#!/usr/bin/env bash
# Writes the workflow_dispatch inputs to the job summary.
#
# Env:
#   DISPATCH_INPUTS
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${DISPATCH_INPUTS?DISPATCH_INPUTS is required}"

{
  echo "### 🧪 workflow_dispatch inputs"
  echo ""
  echo '```json'
  echo "$DISPATCH_INPUTS"
  echo '```'
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
