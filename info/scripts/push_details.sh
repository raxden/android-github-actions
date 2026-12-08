#!/usr/bin/env bash
# Writes the push details to the job summary.
#
# Env:
#   COMMIT_MESSAGE
#   COMMIT
#   REPOSITORY
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${COMMIT_MESSAGE?COMMIT_MESSAGE is required}"
: "${COMMIT?COMMIT is required}"
: "${REPOSITORY?REPOSITORY is required}"

COMMIT_URL="https://github.com/${REPOSITORY}/commit/${COMMIT}"
{
  echo "### 📦 Push"
  echo ""
  echo "- Head: [\`${COMMIT}\`](${COMMIT_URL})"
  echo "- Message: ${COMMIT_MESSAGE}"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
