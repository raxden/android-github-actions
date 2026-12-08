#!/usr/bin/env bash
# Writes the pull request details to the job summary.
#
# Env:
#   PR_TITLE
#   PR_URL
#   PR_NUMBER
#   PR_BASE_REF
#   PR_HEAD_REF
#   PR_DRAFT
#   PR_MERGED
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${PR_TITLE?PR_TITLE is required}"
: "${PR_URL?PR_URL is required}"
: "${PR_NUMBER?PR_NUMBER is required}"
: "${PR_BASE_REF?PR_BASE_REF is required}"
: "${PR_HEAD_REF?PR_HEAD_REF is required}"
: "${PR_DRAFT?PR_DRAFT is required}"
: "${PR_MERGED?PR_MERGED is required}"

{
  echo "### 🔀 Pull Request"
  echo ""
  echo "- PR: [#${PR_NUMBER}](${PR_URL})"
  echo "- Title: ${PR_TITLE}"
  echo "- Base: \`${PR_BASE_REF}\` → Head: \`${PR_HEAD_REF}\`"
  echo "- Draft: \`${PR_DRAFT}\`  Merged: \`${PR_MERGED}\`"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
