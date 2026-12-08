#!/usr/bin/env bash
# Resolves the Gradle task and the artifact paths to upload.
#
# Env:
#   ARTIFACT
#   BUILD_TYPE
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${ARTIFACT?ARTIFACT is required}"
: "${BUILD_TYPE?BUILD_TYPE is required}"

if [[ ! "$BUILD_TYPE" =~ ^[A-Za-z0-9]+$ ]]; then
  echo "::error::Invalid build-type '$BUILD_TYPE' (expected letters and digits only)"
  exit 1
fi

artifact="$ARTIFACT"

case "$artifact" in
  AAB)
    task="bundle$BUILD_TYPE"
    paths=$'**/build/outputs/bundle/**/*.aab\n**/build/outputs/mapping/**/mapping.txt'
    ;;
  APK)
    task="assemble$BUILD_TYPE"
    paths=$'**/build/outputs/apk/**/*.apk\n**/build/outputs/mapping/**/mapping.txt'
    ;;
  AAR)
    task="assemble$BUILD_TYPE"
    paths=$'**/build/outputs/aar/**/*.aar\n**/build/outputs/mapping/**/mapping.txt'
    ;;
esac

echo "task=$task" >> "$GITHUB_OUTPUT"
{
  echo "paths<<EOF"
  echo "$paths"
  echo "EOF"
} >> "$GITHUB_OUTPUT"
