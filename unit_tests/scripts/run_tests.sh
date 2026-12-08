#!/usr/bin/env bash
# Runs the Gradle unit test task for a build type.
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
task="test${BUILD_TYPE}UnitTest"
echo "::group::./gradlew $task"
# shellcheck disable=SC2086
./gradlew "$task" --stacktrace $GRADLE_ARGS
echo "::endgroup::"
