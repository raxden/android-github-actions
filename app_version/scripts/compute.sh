#!/usr/bin/env bash
# Validates MAJOR.MINOR.PATCH and computes the Android versionCode.
#
# Env:
#   VERSION
#   MUST_EXIST
#   GITHUB_OUTPUT (set by the runner)

set -euo pipefail

: "${VERSION?VERSION is required}"
: "${MUST_EXIST?MUST_EXIST is required}"

if [[ ! "$VERSION" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "::error title=Invalid version::'${VERSION}' is not MAJOR.MINOR.PATCH"
  exit 1
fi

if [[ "$MUST_EXIST" == "true" ]] && ! git rev-parse -q --verify "refs/tags/${VERSION}" > /dev/null; then
  echo "::error title=Unknown tag::Tag '${VERSION}' does not exist"
  exit 1
fi

major=$(( 10#${BASH_REMATCH[1]} ))
minor=$(( 10#${BASH_REMATCH[2]} ))
patch=$(( 10#${BASH_REMATCH[3]} ))

# versionCode = MAJOR*10000000 + MINOR*100000 + PATCH (Play max 2100000000)
if (( patch > 99999 || minor > 99 || major > 209 )); then
  echo "::error title=Version out of range::'${VERSION}' exceeds the versionCode limits (PATCH <= 99999, MINOR <= 99, MAJOR <= 209)"
  exit 1
fi

code=$(( major * 10000000 + minor * 100000 + patch ))
echo "Version $VERSION -> versionCode $code"
{
  echo "name=$VERSION"
  echo "code=$code"
} >> "$GITHUB_OUTPUT"
