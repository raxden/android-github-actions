#!/usr/bin/env bash
# Runs the Gradle detekt task.
#
# Env:
#   GRADLE_ARGS

set -euo pipefail

: "${GRADLE_ARGS?GRADLE_ARGS is required}"

echo "::group::./gradlew detekt"
# shellcheck disable=SC2086
./gradlew detekt --stacktrace $GRADLE_ARGS
echo "::endgroup::"
