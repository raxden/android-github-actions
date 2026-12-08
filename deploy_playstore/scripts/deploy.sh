#!/usr/bin/env bash
# Runs the Gradle publishBundle task.
#
# Env:
#   GRADLE_ARGS

set -euo pipefail

: "${GRADLE_ARGS?GRADLE_ARGS is required}"

echo "::group::./gradlew publishBundle"
# shellcheck disable=SC2086
./gradlew publishBundle $GRADLE_ARGS
echo "::endgroup::"
