#!/usr/bin/env bash
# Writes the Play Store deploy summary and a notice.
#
# Env:
#   VERSION_NAME
#   VERSION_CODE
#   TRACK
#   BUILD_TYPE
#   COMMIT_SHA
#   REPOSITORY
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${VERSION_NAME?VERSION_NAME is required}"
: "${VERSION_CODE?VERSION_CODE is required}"
: "${TRACK?TRACK is required}"
: "${BUILD_TYPE?BUILD_TYPE is required}"
: "${COMMIT_SHA?COMMIT_SHA is required}"
: "${REPOSITORY?REPOSITORY is required}"

aab=$(find . -type f -name '*.aab' -not -path './.git/*' | sort | head -n 1)
short="${COMMIT_SHA:0:7}"

{
  echo "## 🚀 Play Store"
  echo ""
  echo "| Item | Value |"
  echo "|---|---|"
  if [[ -n "$VERSION_NAME" ]]; then echo "| Version name | \`$VERSION_NAME\` |"; fi
  if [[ -n "$VERSION_CODE" ]]; then echo "| Version code | \`$VERSION_CODE\` |"; fi
  if [[ -n "$TRACK" ]]; then echo "| Track | \`$TRACK\` |"; fi
  if [[ -n "$aab" ]]; then
    size=$(wc -c < "$aab" | tr -d ' ')
    size_h=$(numfmt --to=iec --suffix=B "$size" 2>/dev/null || echo "$size B")
    echo "| AAB | \`$(basename "$aab")\` ($size_h) |"
    echo "| SHA256 | \`$(sha256sum "$aab" | cut -d' ' -f1)\` |"
  fi
  echo "| Commit | [\`$short\`](https://github.com/$REPOSITORY/commit/$COMMIT_SHA) |"
  echo ""
  echo "<details><summary>Build details</summary>"
  echo ""
  echo "- Build type: \`$BUILD_TYPE\`"
  echo "</details>"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"

msg="Published"
if [[ -n "$VERSION_NAME" ]]; then msg="$msg $VERSION_NAME"; fi
if [[ -n "$VERSION_CODE" ]]; then msg="$msg ($VERSION_CODE)"; fi
if [[ -n "$TRACK" ]]; then msg="$msg to $TRACK"; fi
echo "::notice title=Play Store::$msg"
