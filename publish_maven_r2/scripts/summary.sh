#!/usr/bin/env bash
# Writes the publish summary and a notice.
#
# Env:
#   DRY_RUN
#   PUBLIC_URL
#   GITHUB_STEP_SUMMARY (set by the runner)
#   RUNNER_TEMP (set by the runner)

set -euo pipefail

: "${DRY_RUN?DRY_RUN is required}"
: "${PUBLIC_URL?PUBLIC_URL is required}"

PUBLIC_URL="${PUBLIC_URL%/}"
tsv="$RUNNER_TEMP/publish-maven-r2-versions.tsv"
group_path="com/raxdenstudios"

notice=""
{
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "## Dry run: would publish to Maven repo on R2 (nothing uploaded)"
  else
    echo "## Published to Maven repo on R2"
  fi
  echo ""
  echo "| Artifact | Version | URL |"
  echo "|---|---|---|"
  while IFS=$'\t' read -r artifact version; do
    echo "| \`$artifact\` | \`$version\` | $PUBLIC_URL/$group_path/$artifact/$version/ |"
    notice="${notice}${notice:+, }$artifact $version"
  done < "$tsv"
  echo ""
} >> "$GITHUB_STEP_SUMMARY"

if [[ "$DRY_RUN" == "true" ]]; then
  echo "::notice title=Maven R2 dry-run::Would publish $notice"
else
  echo "::notice title=Maven R2 publish::Published $notice"
fi
