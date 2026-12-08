#!/usr/bin/env bash
# Writes the Detekt result and the reports link to the job summary.
#
# Env:
#   DETEKT_OUTCOME
#   UPLOAD_ON_SUCCESS
#   REPORTS_URL
#   REPORTS_ID
#   REPOSITORY
#   RUN_ID
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${DETEKT_OUTCOME?DETEKT_OUTCOME is required}"
: "${UPLOAD_ON_SUCCESS?UPLOAD_ON_SUCCESS is required}"
: "${REPORTS_URL?REPORTS_URL is required}"
: "${REPORTS_ID?REPORTS_ID is required}"
: "${REPOSITORY?REPOSITORY is required}"
: "${RUN_ID?RUN_ID is required}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

status="$DETEKT_OUTCOME"
show_reports="false"

if [[ "$status" != "success" || "$UPLOAD_ON_SUCCESS" == "true" ]]; then
  show_reports="true"
fi

reports_url="$REPORTS_URL"
artifacts_fallback="https://github.com/$REPOSITORY/actions/runs/$RUN_ID#artifacts"

# Issue count: prefer SARIF, fall back to checkstyle-style XML
issues=$(python3 -I "$here/count_issues.py")

{
  echo "## Detekt"
  echo ""
  if [[ -n "$issues" ]]; then
    echo "- Result: **$status** — **$issues** issue(s)"
  else
    echo "- Result: **$status**"
  fi
  if [[ "$show_reports" == "true" ]]; then
    if [[ -n "$reports_url" ]]; then
      echo "- Reports: [detekt-reports-$REPORTS_ID]($reports_url)"
    else
      echo "- Reports: [artifacts]($artifacts_fallback)"
    fi
  fi
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
