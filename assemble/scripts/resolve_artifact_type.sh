#!/usr/bin/env bash
# Resolves the artifact type (APK, AAB or AAR), auto-detecting it when empty.
#
# Env:
#   INPUT_ARTIFACT_TYPE
#   BUILD_TYPE
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${INPUT_ARTIFACT_TYPE?INPUT_ARTIFACT_TYPE is required}"
: "${BUILD_TYPE?BUILD_TYPE is required}"

artifact="$INPUT_ARTIFACT_TYPE"

if [[ -z "$artifact" ]]; then
  bundleTask="bundle${BUILD_TYPE}"
  echo "Auto-detecting artifact-type via task: ${bundleTask}"

  # Cheaper than `tasks --all`: `help --task` only resolves the task name.
  # Gradle accepts camelCase/prefix abbreviations, so a library's
  # bundle<BuildType>Aar would also resolve; only an exact
  # `[:<project>]:bundle<BuildType>` path line counts as an application.
  # Output format: a "Path" heading followed by indented path lines.
  # stdout is captured as-is (no -q); stderr is discarded.
  helpOutput="$(./gradlew help --task "${bundleTask}" --console=plain 2>/dev/null || true)"
  if grep -Eq "^[[:space:]]*(:[^[:space:]]+)?:${bundleTask}[[:space:]]*$" <<< "$helpOutput"; then
    artifact="AAB"   # application
  else
    artifact="AAR"   # library
  fi
fi

case "$artifact" in
  APK|AAB|AAR) ;;
  *)
    echo "artifact-type must be APK|AAB|AAR (or empty for auto)"
    exit 1
    ;;
esac

echo "artifact=$artifact" >> "$GITHUB_OUTPUT"
