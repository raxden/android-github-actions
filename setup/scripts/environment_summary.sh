#!/usr/bin/env bash
# Writes the build environment to the job summary (debug runs only).
#
# Env:
#   INPUT_DISTRIBUTION
#   INPUT_JAVA_VERSION
#   INPUT_GRADLE_CACHE
#   INPUT_GRADLE_CACHE_CLEANUP
#   INPUT_GRADLE_CACHE_READ_ONLY
#   GITHUB_STEP_SUMMARY (set by the runner)
#   HOME (set by the runner)

set -euo pipefail

: "${INPUT_DISTRIBUTION?INPUT_DISTRIBUTION is required}"
: "${INPUT_JAVA_VERSION?INPUT_JAVA_VERSION is required}"
: "${INPUT_GRADLE_CACHE?INPUT_GRADLE_CACHE is required}"
: "${INPUT_GRADLE_CACHE_CLEANUP?INPUT_GRADLE_CACHE_CLEANUP is required}"
: "${INPUT_GRADLE_CACHE_READ_ONLY?INPUT_GRADLE_CACHE_READ_ONLY is required}"

{
  echo "## ⚙️ Build Environment"
  echo ""

  echo "- JDK distribution: ${INPUT_DISTRIBUTION}"
  echo "- Java version: ${INPUT_JAVA_VERSION}"
  echo "- Gradle cache enabled: ${INPUT_GRADLE_CACHE}"
  echo "- Gradle cache cleanup: ${INPUT_GRADLE_CACHE_CLEANUP}"
  echo "- Gradle cache read-only: ${INPUT_GRADLE_CACHE_READ_ONLY}"
  echo ""

  echo "### Java"
  echo '```'
  java -version 2>&1
  echo '```'

  echo ""

  echo "### Gradle"
  echo '```'
  ./gradlew --version || gradle --version || true
  echo '```'

  echo ""

  echo "### Gradle user home"
  echo '```'
  echo "$HOME/.gradle"
  du -sh "$HOME/.gradle" || true
  echo '```'

} >> "$GITHUB_STEP_SUMMARY"
