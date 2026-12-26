#!/usr/bin/env bash
# Regenerates maven-metadata.xml for the published artifacts.
#
# Env:
#   DRY_RUN
#   PUBLIC_URL
#   STAGING_DIR
#   R2_BUCKET
#   ACCOUNT_ID
#   AWS_ACCESS_KEY_ID
#   AWS_SECRET_ACCESS_KEY
#   UPLOAD_JOBS
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${DRY_RUN?DRY_RUN is required}"
: "${PUBLIC_URL?PUBLIC_URL is required}"
: "${STAGING_DIR?STAGING_DIR is required}"
: "${R2_BUCKET?R2_BUCKET is required}"
: "${ACCOUNT_ID?ACCOUNT_ID is required}"
: "${AWS_ACCESS_KEY_ID?AWS_ACCESS_KEY_ID is required}"
: "${AWS_SECRET_ACCESS_KEY?AWS_SECRET_ACCESS_KEY is required}"
: "${UPLOAD_JOBS?UPLOAD_JOBS is required}"

export UPLOAD_JOBS
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PUBLIC_URL="${PUBLIC_URL%/}"
export PUBLIC_URL STAGING_DIR
if [[ "$DRY_RUN" != "true" ]]; then
  R2_ENDPOINT="https://${ACCOUNT_ID}.r2.cloudflarestorage.com"
  export R2_ENDPOINT
fi
mapfile -t artifacts < <(cut -f1 "$RUNNER_TEMP/publish-maven-r2-versions.tsv" | sort -u)
"$here/regenerate_metadata.sh" "${artifacts[@]}"
