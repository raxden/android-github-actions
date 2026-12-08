#!/usr/bin/env bash
# Regenerates maven-metadata.xml for the copied artifacts.
#
# Env:
#   GROUP_PATH
#   R2_BUCKET
#   ACCOUNT_ID
#   AWS_ACCESS_KEY_ID
#   AWS_SECRET_ACCESS_KEY
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${GROUP_PATH?GROUP_PATH is required}"
: "${R2_BUCKET?R2_BUCKET is required}"
: "${ACCOUNT_ID?ACCOUNT_ID is required}"
: "${AWS_ACCESS_KEY_ID?AWS_ACCESS_KEY_ID is required}"
: "${AWS_SECRET_ACCESS_KEY?AWS_SECRET_ACCESS_KEY is required}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

R2_ENDPOINT="https://${ACCOUNT_ID}.r2.cloudflarestorage.com"
export R2_ENDPOINT
GROUP_PATH="${GROUP_PATH#/}"
export GROUP_PATH="${GROUP_PATH%/}"
mapfile -t artifacts < "$RUNNER_TEMP/backfill-maven-r2-artifacts.txt"
if [[ ${#artifacts[@]} -eq 0 ]]; then
  echo "::error::No artifacts found at the source"
  exit 1
fi
"$here/../../publish_maven_r2/scripts/regenerate_metadata.sh" "${artifacts[@]}"
echo "::notice title=Maven R2 backfill::Metadata regenerated for ${#artifacts[@]} artifacts"
