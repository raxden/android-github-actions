#!/usr/bin/env bash
# Builds the signed staging Maven repo with Gradle.
#
# Env:
#   SIGNING_KEY
#   SIGNING_KEY_ID
#   SIGNING_PASSWORD
#   INPUT_STAGING_DIR
#   INPUT_GRADLE_ARGS
#   TASKS

set -euo pipefail

: "${SIGNING_KEY?SIGNING_KEY is required}"
: "${SIGNING_KEY_ID?SIGNING_KEY_ID is required}"
: "${SIGNING_PASSWORD?SIGNING_PASSWORD is required}"
: "${INPUT_STAGING_DIR?INPUT_STAGING_DIR is required}"
: "${INPUT_GRADLE_ARGS?INPUT_GRADLE_ARGS is required}"
: "${TASKS?TASKS is required}"

if [[ -z "$INPUT_STAGING_DIR" || "$INPUT_STAGING_DIR" == "/" || "$INPUT_STAGING_DIR" == "." || "$INPUT_STAGING_DIR" == ".." || "$INPUT_STAGING_DIR" == /* || "$INPUT_STAGING_DIR" == *..* ]]; then
  echo "::error::staging-dir must be a relative path inside the workspace"
  exit 1
fi
rm -rf "$INPUT_STAGING_DIR"

echo "::group::./gradlew $TASKS"
# shellcheck disable=SC2086
./gradlew $TASKS $INPUT_GRADLE_ARGS
echo "::endgroup::"
