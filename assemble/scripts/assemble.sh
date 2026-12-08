#!/usr/bin/env bash
# Runs the Gradle assemble or bundle task.
#
# Env:
#   TASK
#   GRADLE_ARGS

set -euo pipefail

: "${TASK?TASK is required}"
: "${GRADLE_ARGS?GRADLE_ARGS is required}"

echo "::group::./gradlew $TASK"
# shellcheck disable=SC2086
./gradlew "$TASK" --stacktrace $GRADLE_ARGS
echo "::endgroup::"
