#!/usr/bin/env bash
# Writes the Firebase distribution summary and a notice.
#
# Env:
#   VERSION_NAME
#   VERSION_CODE
#   BUILD_TYPE
#   ARTIFACT_TYPE
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${VERSION_NAME?VERSION_NAME is required}"
: "${VERSION_CODE?VERSION_CODE is required}"
: "${BUILD_TYPE?BUILD_TYPE is required}"
: "${ARTIFACT_TYPE?ARTIFACT_TYPE is required}"

version=""
if [[ -n "$VERSION_NAME" ]]; then version="$VERSION_NAME"; fi
if [[ -n "$VERSION_CODE" ]]; then version="$version ($VERSION_CODE)"; fi
version="${version# }"

{
  echo "## 🚀 Firebase App Distribution"
  echo ""
  if [[ -n "$version" ]]; then
    echo "✅ Distributed **$version** (\`$BUILD_TYPE\`, $ARTIFACT_TYPE)"
  else
    echo "✅ Distributed \`$BUILD_TYPE\` ($ARTIFACT_TYPE)"
  fi
  echo ""
} >> "$GITHUB_STEP_SUMMARY"

echo "::notice title=Firebase::Distributed ${version:-$BUILD_TYPE}"
