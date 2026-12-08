#!/usr/bin/env bash
# Writes the produced files output and the job summary.
#
# Env:
#   JOB_STATUS
#   ARTIFACT
#   BUILD_TYPE
#   UPLOAD_FILES
#   RETENTION_DAYS
#   OUTPUT_PATHS
#   GITHUB_OUTPUT (set by the runner)
#   GITHUB_STEP_SUMMARY (set by the runner)

set -euo pipefail

: "${JOB_STATUS?JOB_STATUS is required}"
: "${ARTIFACT?ARTIFACT is required}"
: "${BUILD_TYPE?BUILD_TYPE is required}"
: "${UPLOAD_FILES?UPLOAD_FILES is required}"
: "${RETENTION_DAYS?RETENTION_DAYS is required}"
: "${OUTPUT_PATHS?OUTPUT_PATHS is required}"

case "$ARTIFACT" in
  AAB) dir="bundle"; ext="aab" ;;
  APK) dir="apk"; ext="apk" ;;
  AAR) dir="aar"; ext="aar" ;;
  *) dir=""; ext="" ;;
esac

files=""
if [[ -n "$ext" ]]; then
  files=$(find . -type f -path "*/build/outputs/${dir}/*" -name "*.${ext}" | sed 's#^\./##' | sort)
fi

{
  echo "files<<EOF"
  echo "$files"
  echo "EOF"
} >> "$GITHUB_OUTPUT"

human_size() { numfmt --to=iec --suffix=B "$1" 2>/dev/null || echo "$1 B"; }

{
  echo "## 📦 Assemble"
  echo ""
  if [[ "$JOB_STATUS" == "success" ]]; then
    echo "✅ **${ARTIFACT:-?}** built"
  else
    echo "❌ Build **$JOB_STATUS**"
  fi
  echo ""
  if [[ -n "$files" ]]; then
    echo "| File | Size | SHA256 |"
    echo "|---|---|---|"
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      size=$(human_size "$(wc -c < "$f" | tr -d ' ')")
      sha="—"
      if [[ "$ext" == "aab" ]]; then
        sha="\`$(sha256sum "$f" | cut -d' ' -f1)\`"
      fi
      echo "| \`$(basename "$f")\` | $size | $sha |"
    done <<< "$files"
    echo ""
  fi
  echo "<details><summary>Build details</summary>"
  echo ""
  echo "- Build type: \`$BUILD_TYPE\`"
  echo "- Upload: \`$UPLOAD_FILES\` (retention \`$RETENTION_DAYS\` days)"
  echo ""
  echo '```'
  echo "$OUTPUT_PATHS"
  echo '```'
  echo "</details>"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"
