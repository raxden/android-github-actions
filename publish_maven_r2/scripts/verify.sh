#!/usr/bin/env bash
# Checks the published versions are served by the public URL.
#
# Env:
#   PUBLIC_URL
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${PUBLIC_URL?PUBLIC_URL is required}"

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PUBLIC_URL="${PUBLIC_URL%/}"
export PUBLIC_URL
"$here/verify_public.sh" "$RUNNER_TEMP/publish-maven-r2-versions.tsv"
