#!/usr/bin/env bash
# Prints the notice explaining why the reports are skipped.
#
# Env:
#   DOWNLOAD
#   BUILD_TYPE
#   RUN_ID

set -euo pipefail

: "${DOWNLOAD?DOWNLOAD is required}"
: "${BUILD_TYPE?BUILD_TYPE is required}"
: "${RUN_ID?RUN_ID is required}"

if [[ "$DOWNLOAD" == "false" ]]; then
  echo "::notice title=Reports skipped::No unit test results or coverage files found in the workspace: no unit tests or coverage were produced, nothing to report."
else
  echo "::notice title=Reports skipped::Artifact unit-tests-${BUILD_TYPE}-${RUN_ID} not found: no unit tests or coverage were produced, nothing to report."
fi
