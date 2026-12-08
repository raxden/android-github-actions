#!/usr/bin/env bash
# Runs the Gradle publishListing task with extra arguments.
#
# Env:
#   GRADLE_ARGS

set -euo pipefail

: "${GRADLE_ARGS?GRADLE_ARGS is required}"

read -r -a args <<< "$GRADLE_ARGS"
echo "::group::./gradlew publishListing"
./gradlew publishListing "${args[@]}"
echo "::endgroup::"
