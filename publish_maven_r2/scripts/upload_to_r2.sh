#!/usr/bin/env bash
# Uploads the staged versions to R2.
#
# Env:
#   INPUT_STAGING_DIR
#   R2_BUCKET
#   ACCOUNT_ID
#   AWS_ACCESS_KEY_ID
#   AWS_SECRET_ACCESS_KEY
#   UPLOAD_JOBS
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${INPUT_STAGING_DIR?INPUT_STAGING_DIR is required}"
: "${R2_BUCKET?R2_BUCKET is required}"
: "${ACCOUNT_ID?ACCOUNT_ID is required}"
: "${AWS_ACCESS_KEY_ID?AWS_ACCESS_KEY_ID is required}"
: "${AWS_SECRET_ACCESS_KEY?AWS_SECRET_ACCESS_KEY is required}"
: "${UPLOAD_JOBS?UPLOAD_JOBS is required}"

export UPLOAD_JOBS
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

R2_ENDPOINT="https://${ACCOUNT_ID}.r2.cloudflarestorage.com"
export R2_ENDPOINT
"$here/upload.sh" "$INPUT_STAGING_DIR" "$RUNNER_TEMP/publish-maven-r2-versions.tsv"
