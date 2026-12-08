#!/usr/bin/env bash
# Validates the inputs and copies the artifacts from the source Maven repo to R2.
#
# Env:
#   SOURCE_URL
#   GROUP_PATH
#   PUBLIC_URL
#   DRY_RUN
#   BACKFILL_JOBS
#   R2_BUCKET
#   ACCOUNT_ID
#   AWS_ACCESS_KEY_ID
#   AWS_SECRET_ACCESS_KEY
#   GITHUB_STEP_SUMMARY (set by the runner)
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${SOURCE_URL?SOURCE_URL is required}"
: "${GROUP_PATH?GROUP_PATH is required}"
: "${PUBLIC_URL?PUBLIC_URL is required}"
: "${DRY_RUN?DRY_RUN is required}"
: "${BACKFILL_JOBS?BACKFILL_JOBS is required}"
: "${R2_BUCKET?R2_BUCKET is required}"
: "${ACCOUNT_ID?ACCOUNT_ID is required}"
: "${AWS_ACCESS_KEY_ID?AWS_ACCESS_KEY_ID is required}"
: "${AWS_SECRET_ACCESS_KEY?AWS_SECRET_ACCESS_KEY is required}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! "$BACKFILL_JOBS" =~ ^[1-9][0-9]*$ ]]; then
  echo "::error::jobs must be a positive integer"
  exit 1
fi
if [[ "$DRY_RUN" != "true" && "$DRY_RUN" != "false" ]]; then
  echo "::error::dry-run must be 'true' or 'false'"
  exit 1
fi
if [[ "$DRY_RUN" == "false" ]]; then
  missing=""
  [[ -n "$R2_BUCKET" ]] || missing="$missing bucket"
  [[ -n "$ACCOUNT_ID" ]] || missing="$missing account-id"
  [[ -n "$AWS_ACCESS_KEY_ID" ]] || missing="$missing access-key-id"
  [[ -n "$AWS_SECRET_ACCESS_KEY" ]] || missing="$missing secret-access-key"
  if [[ -n "$missing" ]]; then
    echo "::error::Missing required inputs (only optional with dry-run):$missing"
    exit 1
  fi
  if [[ ! "$ACCOUNT_ID" =~ ^[A-Za-z0-9]+$ ]]; then
    echo "::error::account-id must be alphanumeric"
    exit 1
  fi
  R2_ENDPOINT="https://${ACCOUNT_ID}.r2.cloudflarestorage.com"
  export R2_ENDPOINT
fi
GROUP_PATH="${GROUP_PATH#/}"
export GROUP_PATH="${GROUP_PATH%/}"
export SUMMARY_FILE="$GITHUB_STEP_SUMMARY"
export ARTIFACTS_FILE="$RUNNER_TEMP/backfill-maven-r2-artifacts.txt"

"$here/backfill.sh"
