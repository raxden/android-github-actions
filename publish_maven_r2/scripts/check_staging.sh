#!/usr/bin/env bash
# Runs the caller's check of the staging repo, before anything is checked or uploaded.
# The check script gets STAGING_DIR and MODULES from the environment.
#
# Env:
#   STAGING_CHECK  bash script of the calling repository, relative to the workspace
#   STAGING_DIR    staging Maven repo built by Gradle
#   MODULES        JSON array of the Gradle module paths

set -euo pipefail

: "${STAGING_CHECK:?STAGING_CHECK is required}"
: "${STAGING_DIR:?STAGING_DIR is required}"
: "${MODULES:?MODULES is required}"

# A wrong path must stop the run: skipping the check would publish unchecked artifacts.
if [[ ! -f "$STAGING_CHECK" ]]; then
  echo "::error::staging-check script not found: $STAGING_CHECK (the path is relative to the workspace; is it checked out?)"
  exit 1
fi

export STAGING_DIR MODULES
if ! bash "$STAGING_CHECK"; then
  echo "::error::Staging check failed: $STAGING_CHECK. Nothing was uploaded"
  exit 1
fi
