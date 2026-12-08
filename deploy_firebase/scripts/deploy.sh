#!/usr/bin/env bash
# Runs the Gradle appDistributionUpload task for a build type.
#
# Env:
#   BUILD_TYPE
#   GRADLE_ARGS

set -euo pipefail

: "${BUILD_TYPE?BUILD_TYPE is required}"
: "${GRADLE_ARGS?GRADLE_ARGS is required}"

if [[ ! "$BUILD_TYPE" =~ ^[A-Za-z0-9]+$ ]]; then
  echo "::error::Invalid build-type '$BUILD_TYPE' (expected letters and digits only)"
  exit 1
fi
task=":app:appDistributionUpload$BUILD_TYPE"
echo "::group::./gradlew $task"
# shellcheck disable=SC2086
./gradlew "$task" $GRADLE_ARGS
echo "::endgroup::"
