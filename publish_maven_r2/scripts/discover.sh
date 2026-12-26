#!/usr/bin/env bash
# Lists the staged versions and checks they are not published yet; writes the published output.
#
# Env:
#   DRY_RUN
#   PUBLIC_URL
#   INPUT_STAGING_DIR
#   R2_BUCKET
#   ACCOUNT_ID
#   AWS_ACCESS_KEY_ID
#   AWS_SECRET_ACCESS_KEY
#   UPLOAD_JOBS
#   GITHUB_OUTPUT (set by the runner)
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${DRY_RUN?DRY_RUN is required}"
: "${PUBLIC_URL?PUBLIC_URL is required}"
: "${INPUT_STAGING_DIR?INPUT_STAGING_DIR is required}"
: "${R2_BUCKET?R2_BUCKET is required}"
: "${ACCOUNT_ID?ACCOUNT_ID is required}"
: "${AWS_ACCESS_KEY_ID?AWS_ACCESS_KEY_ID is required}"
: "${AWS_SECRET_ACCESS_KEY?AWS_SECRET_ACCESS_KEY is required}"
: "${UPLOAD_JOBS?UPLOAD_JOBS is required}"

export UPLOAD_JOBS
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PUBLIC_URL="${PUBLIC_URL%/}"
export PUBLIC_URL
if [[ "$DRY_RUN" != "true" ]]; then
  R2_ENDPOINT="https://${ACCOUNT_ID}.r2.cloudflarestorage.com"
  export R2_ENDPOINT
fi
tsv="$RUNNER_TEMP/publish-maven-r2-versions.tsv"
"$here/discover_and_check.sh" "$INPUT_STAGING_DIR" "$tsv"

published=$(jq -R -s -c 'split("\n") | map(select(length > 0) | split("\t") | {artifact: .[0], version: .[1]})' "$tsv")
echo "published=$published" >> "$GITHUB_OUTPUT"
